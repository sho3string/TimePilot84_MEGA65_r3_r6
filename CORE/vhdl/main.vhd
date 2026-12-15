----------------------------------------------------------------------------------
-- MiSTer2MEGA65 Framework
--
-- Wrapper for the MiSTer core that runs exclusively in the core's clock domanin
--
-- Time Pilot '84 for MEGA65: wraps the MiSTer core's TimePilot84 module (the part of Arcade-TimePilot84.sv
-- that is not MiSTer framework glue: input mapping, DIP switches, palette)
--
-- MiSTer2MEGA65 done by sy2002 and MJoergen in 2022 and licensed under GPL v3
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.video_modes_pkg.all;

entity main is
   generic (
      G_VDNUM                 : natural                     -- amount of virtual drives
   );
   port (
      clk_main_i              : in  std_logic;
      reset_soft_i            : in  std_logic;
      reset_hard_i            : in  std_logic;
      pause_i                 : in  std_logic;

      -- MiSTer core main clock speed:
      -- Make sure you pass very exact numbers here, because they are used for avoiding clock drift at derived clocks
      clk_main_speed_i        : in  natural;

      -- Video output: native Time Pilot '84 timing, 384 x 264 total, 256 x 224 visible, 6.144 MHz pixel clock enable
      video_ce_o              : out std_logic;
      video_ce_ovl_o          : out std_logic;
      video_red_o             : out std_logic_vector(7 downto 0);
      video_green_o           : out std_logic_vector(7 downto 0);
      video_blue_o            : out std_logic_vector(7 downto 0);
      video_vs_o              : out std_logic;              -- high active
      video_hs_o              : out std_logic;              -- high active
      video_hblank_o          : out std_logic;
      video_vblank_o          : out std_logic;

      -- Audio output (Signed PCM)
      audio_left_o            : out signed(15 downto 0);
      audio_right_o           : out signed(15 downto 0);

      -- M2M Keyboard interface
      kb_key_num_i            : in  integer range 0 to 79;    -- cycles through all MEGA65 keys
      kb_key_pressed_n_i      : in  std_logic;                -- low active: debounced feedback: is kb_key_num_i pressed right now?

      -- MEGA65 joysticks and paddles/mouse/potentiometers
      joy_1_up_n_i            : in  std_logic;
      joy_1_down_n_i          : in  std_logic;
      joy_1_left_n_i          : in  std_logic;
      joy_1_right_n_i         : in  std_logic;
      joy_1_fire_n_i          : in  std_logic;

      joy_2_up_n_i            : in  std_logic;
      joy_2_down_n_i          : in  std_logic;
      joy_2_left_n_i          : in  std_logic;
      joy_2_right_n_i         : in  std_logic;
      joy_2_fire_n_i          : in  std_logic;

      pot1_x_i                : in  std_logic_vector(7 downto 0);
      pot1_y_i                : in  std_logic_vector(7 downto 0);
      pot2_x_i                : in  std_logic_vector(7 downto 0);
      pot2_y_i                : in  std_logic_vector(7 downto 0);

      -- DIP switches (high active, bit numbering as in the MiSTer MRA file)
      dip_sw_i                : in  std_logic_vector(15 downto 0);

      -- ROM download: the byte stream of the MiSTer MRA ROM layout (ioctl_index 0), clocked by dn_clk_i
      dn_clk_i                : in  std_logic;
      dn_addr_i               : in  std_logic_vector(24 downto 0);
      dn_data_i               : in  std_logic_vector(7 downto 0);
      dn_wr_i                 : in  std_logic
   );
end entity main;

architecture synthesis of main is

-- MEGA65 key numbers (see keyboard.vhd)
constant m65_return        : integer := 1;
constant m65_horz_crsr     : integer := 2;   -- cursor right
constant m65_vert_crsr     : integer := 7;   -- cursor down
constant m65_5             : integer := 16;
constant m65_6             : integer := 19;
constant m65_9             : integer := 32;
constant m65_1             : integer := 56;
constant m65_ctrl          : integer := 58;
constant m65_2             : integer := 59;
constant m65_space         : integer := 60;
constant m65_alt           : integer := 66;
constant m65_up_crsr       : integer := 73;
constant m65_left_crsr     : integer := 74;

signal keyboard_n          : std_logic_vector(79 downto 0);

signal reset_n             : std_logic;

-- Low active game inputs
signal m_up1_n, m_down1_n, m_left1_n, m_right1_n, m_shot1_n, m_missile1_n : std_logic;
signal m_up2_n, m_down2_n, m_left2_n, m_right2_n, m_shot2_n, m_missile2_n : std_logic;
signal m_start1_n, m_start2_n, m_coin1_n, m_coin2_n, m_service_n          : std_logic;

-- Core video
signal core_ce_pix         : std_logic;
signal core_hs_n           : std_logic;
signal core_vs_n           : std_logic;
signal core_hblank         : std_logic;
signal core_vblank         : std_logic;
signal core_r              : std_logic_vector(3 downto 0);
signal core_g              : std_logic_vector(3 downto 0);
signal core_b              : std_logic_vector(3 downto 0);
signal core_sound          : std_logic_vector(15 downto 0);

signal ovl_div             : std_logic := '0';

-- Color tones based on the measured outputs of the weighted resistor DAC on the PCB (from Arcade-TimePilot84.sv)
type color_lut_t is array (0 to 15) of std_logic_vector(7 downto 0);
constant C_TP84_COLOR : color_lut_t := (
   std_logic_vector(to_unsigned(  0, 8)), std_logic_vector(to_unsigned( 14, 8)),
   std_logic_vector(to_unsigned( 31, 8)), std_logic_vector(to_unsigned( 45, 8)),
   std_logic_vector(to_unsigned( 66, 8)), std_logic_vector(to_unsigned( 80, 8)),
   std_logic_vector(to_unsigned( 96, 8)), std_logic_vector(to_unsigned(111, 8)),
   std_logic_vector(to_unsigned(144, 8)), std_logic_vector(to_unsigned(158, 8)),
   std_logic_vector(to_unsigned(175, 8)), std_logic_vector(to_unsigned(190, 8)),
   std_logic_vector(to_unsigned(210, 8)), std_logic_vector(to_unsigned(225, 8)),
   std_logic_vector(to_unsigned(241, 8)), std_logic_vector(to_unsigned(255, 8))
);

begin

   reset_n <= not (reset_soft_i or reset_hard_i);

   -- Inputs: keyboard and joysticks are OR-ed (low active: AND-ed), like the MiSTer core does it
   m_up1_n      <= joy_1_up_n_i    and keyboard_n(m65_up_crsr);
   m_down1_n    <= joy_1_down_n_i  and keyboard_n(m65_vert_crsr);
   m_left1_n    <= joy_1_left_n_i  and keyboard_n(m65_left_crsr);
   m_right1_n   <= joy_1_right_n_i and keyboard_n(m65_horz_crsr);
   m_shot1_n    <= joy_1_fire_n_i  and keyboard_n(m65_space) and keyboard_n(m65_ctrl);
   -- The MEGA65 joystick has only one button: the fire button of joystick 2 fires missiles for player 1
   m_missile1_n <= joy_2_fire_n_i  and keyboard_n(m65_return) and keyboard_n(m65_alt);

   m_up2_n      <= joy_2_up_n_i    and keyboard_n(m65_up_crsr);
   m_down2_n    <= joy_2_down_n_i  and keyboard_n(m65_vert_crsr);
   m_left2_n    <= joy_2_left_n_i  and keyboard_n(m65_left_crsr);
   m_right2_n   <= joy_2_right_n_i and keyboard_n(m65_horz_crsr);
   m_shot2_n    <= joy_2_fire_n_i  and keyboard_n(m65_space) and keyboard_n(m65_ctrl);
   m_missile2_n <= keyboard_n(m65_return) and keyboard_n(m65_alt);

   m_start1_n   <= keyboard_n(m65_1);
   m_start2_n   <= keyboard_n(m65_2);
   m_coin1_n    <= keyboard_n(m65_5);
   m_coin2_n    <= keyboard_n(m65_6);
   m_service_n  <= keyboard_n(m65_9);

   i_tp84 : entity work.timepilot84
      port map (
         reset          => reset_n,                                     -- low active
         clk_49m        => clk_main_i,
         coin           => m_coin2_n & m_coin1_n,
         start_buttons  => m_start2_n & m_start1_n,
         p1_joystick    => m_right1_n & m_left1_n & m_down1_n & m_up1_n,
         p2_joystick    => m_right2_n & m_left2_n & m_down2_n & m_up2_n,
         p1_buttons     => '1' & m_missile1_n & m_shot1_n,
         p2_buttons     => m_missile2_n & m_shot2_n,
         btn_service    => m_service_n,
         dip_sw         => not dip_sw_i,                                -- the core expects low active DIP switches
         video_hsync    => core_hs_n,
         video_vsync    => core_vs_n,
         video_csync    => open,
         video_hblank   => core_hblank,
         video_vblank   => core_vblank,
         ce_pix         => core_ce_pix,
         video_r        => core_r,
         video_g        => core_g,
         video_b        => core_b,
         sound          => core_sound,
         is_set3        => '0',                                         -- Set 1 (tp84) ROM layout
         h_center       => "0000",
         v_center       => "0000",
         clk_dl         => dn_clk_i,
         ioctl_addr     => dn_addr_i,
         ioctl_data     => dn_data_i,
         ioctl_wr       => dn_wr_i,
         pause          => not pause_i,                                 -- low active: halts the main CPU
         underclock     => '0',                                         -- native timing (60.6 Hz)
         hs_address     => (others => '0'),                             -- no hiscore saving (yet)
         hs_data_in     => (others => '0'),
         hs_data_out    => open,
         hs_write       => '0',
         hs_access      => '0'
      ); -- i_tp84

   -- Register the video signals with the pixel clock enable so that they stay aligned
   p_video : process (clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         if core_ce_pix = '1' then
            video_red_o    <= C_TP84_COLOR(to_integer(unsigned(core_r)));
            video_green_o  <= C_TP84_COLOR(to_integer(unsigned(core_g)));
            video_blue_o   <= C_TP84_COLOR(to_integer(unsigned(core_b)));
            video_hs_o     <= not core_hs_n;
            video_vs_o     <= not core_vs_n;
            video_hblank_o <= core_hblank;
            video_vblank_o <= core_vblank;
         end if;
      end if;
   end process p_video;

   video_ce_o <= core_ce_pix;

   -- OSM overlay on the analog output: clk_main_i / 2 (about 24.6 MHz), i.e. four OSM pixels per game pixel
   p_ovl : process (clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         ovl_div <= not ovl_div;
      end if;
   end process p_ovl;
   video_ce_ovl_o <= ovl_div;

   audio_left_o  <= signed(core_sound);
   audio_right_o <= signed(core_sound);

   i_keyboard : entity work.keyboard
      port map (
         clk_main_i           => clk_main_i,

         -- Interface to the MEGA65 keyboard
         key_num_i            => kb_key_num_i,
         key_pressed_n_i      => kb_key_pressed_n_i,

         -- 80 low active key states, indexed by the MEGA65 key number
         example_n_o          => keyboard_n
      ); -- i_keyboard

end architecture synthesis;
