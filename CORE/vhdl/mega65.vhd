----------------------------------------------------------------------------------
-- MiSTer2MEGA65 Framework
--
-- MEGA65 main file that contains the whole machine
--
-- MiSTer2MEGA65 done by sy2002 and MJoergen in 2022 and licensed under GPL v3
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.globals.all;
use work.types_pkg.all;
use work.video_modes_pkg.all;

library xpm;
use xpm.vcomponents.all;

entity MEGA65_Core is
generic (
   G_BOARD : string                                         -- Which platform are we running on.
);
port (
   --------------------------------------------------------------------------------------------------------
   -- QNICE Clock Domain
   --------------------------------------------------------------------------------------------------------

   -- Get QNICE clock from the framework: for the vdrives as well as for RAMs and ROMs
   qnice_clk_i             : in  std_logic;
   qnice_rst_i             : in  std_logic;

   -- Video and audio mode control
   qnice_dvi_o             : out std_logic;              -- 0=HDMI (with sound), 1=DVI (no sound)
   qnice_video_mode_o      : out video_mode_type;        -- Defined in video_modes_pkg.vhd
   qnice_osm_cfg_scaling_o : out std_logic_vector(8 downto 0);
   qnice_scandoubler_o     : out std_logic;              -- 0 = no scandoubler, 1 = scandoubler
   qnice_audio_mute_o      : out std_logic;
   qnice_audio_filter_o    : out std_logic;
   qnice_zoom_crop_o       : out std_logic;
   qnice_hdmi_view_size_o  : out std_logic_vector(1 downto 0) := (others => '0');
   qnice_ascal_mode_o      : out std_logic_vector(1 downto 0);
   qnice_ascal_polyphase_o : out std_logic;
   qnice_ascal_triplebuf_o : out std_logic;
   qnice_retro15kHz_o      : out std_logic;              -- 0 = normal frequency, 1 = retro 15 kHz frequency
   qnice_csync_o           : out std_logic;              -- 0 = normal HS/VS, 1 = Composite Sync  

   -- Flip joystick ports
   qnice_flip_joyports_o   : out std_logic;

   -- On-Screen-Menu selections
   qnice_osm_control_i     : in  std_logic_vector(255 downto 0);

   -- QNICE general purpose register
   qnice_gp_reg_i          : in  std_logic_vector(255 downto 0);

   -- Core-specific devices
   qnice_dev_id_i          : in  std_logic_vector(15 downto 0);
   qnice_dev_addr_i        : in  std_logic_vector(27 downto 0);
   qnice_dev_data_i        : in  std_logic_vector(15 downto 0);
   qnice_dev_data_o        : out std_logic_vector(15 downto 0);
   qnice_dev_ce_i          : in  std_logic;
   qnice_dev_we_i          : in  std_logic;
   qnice_dev_wait_o        : out std_logic;

   --------------------------------------------------------------------------------------------------------
   -- HyperRAM Clock Domain
   --------------------------------------------------------------------------------------------------------

   hr_clk_i                : in  std_logic;
   hr_rst_i                : in  std_logic;
   hr_core_write_o         : out std_logic;
   hr_core_read_o          : out std_logic;
   hr_core_address_o       : out std_logic_vector(31 downto 0);
   hr_core_writedata_o     : out std_logic_vector(15 downto 0);
   hr_core_byteenable_o    : out std_logic_vector( 1 downto 0);
   hr_core_burstcount_o    : out std_logic_vector( 7 downto 0);
   hr_core_readdata_i      : in  std_logic_vector(15 downto 0);
   hr_core_readdatavalid_i : in  std_logic;
   hr_core_waitrequest_i   : in  std_logic;
   hr_high_i               : in  std_logic;  -- Core is too fast
   hr_low_i                : in  std_logic;  -- Core is too slow

   --------------------------------------------------------------------------------------------------------
   -- Video Clock Domain
   --------------------------------------------------------------------------------------------------------

   video_clk_o             : out std_logic;
   video_rst_o             : out std_logic;
   video_ce_o              : out std_logic;
   video_ce_ovl_o          : out std_logic;
   video_red_o             : out std_logic_vector(7 downto 0);
   video_green_o           : out std_logic_vector(7 downto 0);
   video_blue_o            : out std_logic_vector(7 downto 0);
   video_vs_o              : out std_logic;
   video_hs_o              : out std_logic;
   video_hblank_o          : out std_logic;
   video_vblank_o          : out std_logic;

   --------------------------------------------------------------------------------------------------------
   -- Core Clock Domain
   --------------------------------------------------------------------------------------------------------

   clk_i                   : in  std_logic;              -- 100 MHz clock

   -- Share clock and reset with the framework
   main_clk_o              : out std_logic;              -- CORE's 54 MHz clock
   main_rst_o              : out std_logic;              -- CORE's reset, synchronized

   -- M2M's reset manager provides 2 signals:
   --    m2m:   Reset the whole machine: Core and Framework
   --    core:  Only reset the core
   main_reset_m2m_i        : in  std_logic;
   main_reset_core_i       : in  std_logic;

   main_pause_core_i       : in  std_logic;

   -- On-Screen-Menu selections
   main_osm_control_i      : in  std_logic_vector(255 downto 0);

   -- QNICE general purpose register converted to main clock domain
   main_qnice_gp_reg_i     : in  std_logic_vector(255 downto 0);

   -- Audio output (Signed PCM)
   main_audio_left_o       : out signed(15 downto 0);
   main_audio_right_o      : out signed(15 downto 0);

   -- M2M Keyboard interface (incl. power led and drive led)
   main_kb_key_num_i       : in  integer range 0 to 79;  -- cycles through all MEGA65 keys
   main_kb_key_pressed_n_i : in  std_logic;              -- low active: debounced feedback: is kb_key_num_i pressed right now?
   main_power_led_o        : out std_logic;
   main_power_led_col_o    : out std_logic_vector(23 downto 0);
   main_drive_led_o        : out std_logic;
   main_drive_led_col_o    : out std_logic_vector(23 downto 0);

   -- Joysticks and paddles input
   main_joy_1_up_n_i       : in  std_logic;
   main_joy_1_down_n_i     : in  std_logic;
   main_joy_1_left_n_i     : in  std_logic;
   main_joy_1_right_n_i    : in  std_logic;
   main_joy_1_fire_n_i     : in  std_logic;
   main_joy_1_up_n_o       : out std_logic;
   main_joy_1_down_n_o     : out std_logic;
   main_joy_1_left_n_o     : out std_logic;
   main_joy_1_right_n_o    : out std_logic;
   main_joy_1_fire_n_o     : out std_logic;
   main_joy_2_up_n_i       : in  std_logic;
   main_joy_2_down_n_i     : in  std_logic;
   main_joy_2_left_n_i     : in  std_logic;
   main_joy_2_right_n_i    : in  std_logic;
   main_joy_2_fire_n_i     : in  std_logic;
   main_joy_2_up_n_o       : out std_logic;
   main_joy_2_down_n_o     : out std_logic;
   main_joy_2_left_n_o     : out std_logic;
   main_joy_2_right_n_o    : out std_logic;
   main_joy_2_fire_n_o     : out std_logic;

   main_pot1_x_i           : in  std_logic_vector(7 downto 0);
   main_pot1_y_i           : in  std_logic_vector(7 downto 0);
   main_pot2_x_i           : in  std_logic_vector(7 downto 0);
   main_pot2_y_i           : in  std_logic_vector(7 downto 0);
   main_rtc_i              : in  std_logic_vector(64 downto 0);

   -- CBM-488/IEC serial port
   iec_reset_n_o           : out std_logic;
   iec_atn_n_o             : out std_logic;
   iec_clk_en_o            : out std_logic;
   iec_clk_n_i             : in  std_logic;
   iec_clk_n_o             : out std_logic;
   iec_data_en_o           : out std_logic;
   iec_data_n_i            : in  std_logic;
   iec_data_n_o            : out std_logic;
   iec_srq_en_o            : out std_logic;
   iec_srq_n_i             : in  std_logic;
   iec_srq_n_o             : out std_logic;

   -- C64 Expansion Port (aka Cartridge Port)
   cart_en_o               : out std_logic;  -- Enable port, active high
   cart_phi2_o             : out std_logic;
   cart_dotclock_o         : out std_logic;
   cart_dma_i              : in  std_logic;
   cart_reset_oe_o         : out std_logic;
   cart_reset_i            : in  std_logic;
   cart_reset_o            : out std_logic;
   cart_game_oe_o          : out std_logic;
   cart_game_i             : in  std_logic;
   cart_game_o             : out std_logic;
   cart_exrom_oe_o         : out std_logic;
   cart_exrom_i            : in  std_logic;
   cart_exrom_o            : out std_logic;
   cart_nmi_oe_o           : out std_logic;
   cart_nmi_i              : in  std_logic;
   cart_nmi_o              : out std_logic;
   cart_irq_oe_o           : out std_logic;
   cart_irq_i              : in  std_logic;
   cart_irq_o              : out std_logic;
   cart_roml_oe_o          : out std_logic;
   cart_roml_i             : in  std_logic;
   cart_roml_o             : out std_logic;
   cart_romh_oe_o          : out std_logic;
   cart_romh_i             : in  std_logic;
   cart_romh_o             : out std_logic;
   cart_ctrl_oe_o          : out std_logic; -- 0 : tristate (i.e. input), 1 : output
   cart_ba_i               : in  std_logic;
   cart_rw_i               : in  std_logic;
   cart_io1_i              : in  std_logic;
   cart_io2_i              : in  std_logic;
   cart_ba_o               : out std_logic;
   cart_rw_o               : out std_logic;
   cart_io1_o              : out std_logic;
   cart_io2_o              : out std_logic;
   cart_addr_oe_o          : out std_logic; -- 0 : tristate (i.e. input), 1 : output
   cart_a_i                : in  unsigned(15 downto 0);
   cart_a_o                : out unsigned(15 downto 0);
   cart_data_oe_o          : out std_logic; -- 0 : tristate (i.e. input), 1 : output
   cart_d_i                : in  unsigned( 7 downto 0);
   cart_d_o                : out unsigned( 7 downto 0)
);
end entity MEGA65_Core;

architecture synthesis of MEGA65_Core is

---------------------------------------------------------------------------------------------
-- Clocks and active high reset signals for each clock domain
---------------------------------------------------------------------------------------------

signal main_clk               : std_logic;               -- Core main clock
signal main_rst               : std_logic;

---------------------------------------------------------------------------------------------
-- main_clk (MiSTer core's clock)
---------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------
-- qnice_clk
---------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------
-- Time Pilot '84
---------------------------------------------------------------------------------------------

-- Menu items (see config.vhd)
-- Generated together with config.vhd: index of each menu item = bit in the osm_control vector
constant C_MENU_ROTATE          : natural := 2;
constant C_MENU_HDMI_16_9_50    : natural := 6;
constant C_MENU_HDMI_16_9_60    : natural := 7;
constant C_MENU_HDMI_4_3_50     : natural := 8;
constant C_MENU_HDMI_5_4_50     : natural := 9;
constant C_MENU_HDMI_640_60     : natural := 10;
constant C_MENU_HDMI_720_5994   : natural := 11;
constant C_MENU_SVGA_800_60     : natural := 12;
constant C_MENU_VGA_STD         : natural := 18;
constant C_MENU_VGA_15KHZHSVS   : natural := 19;
constant C_MENU_VGA_15KHZCS     : natural := 20;
constant C_MENU_CRT_EMULATION   : natural := 23;
constant C_MENU_HDMI_ZOOM       : natural := 24;
constant C_MENU_IMPROVE_AUDIO   : natural := 25;
constant C_MENU_LIVES_2         : natural := 31;
constant C_MENU_LIVES_3         : natural := 32;
constant C_MENU_LIVES_5         : natural := 33;
constant C_MENU_LIVES_7         : natural := 34;
constant C_MENU_BONUS_10        : natural := 36;
constant C_MENU_BONUS_20        : natural := 37;
constant C_MENU_BONUS_30        : natural := 38;
constant C_MENU_BONUS_40        : natural := 39;
constant C_MENU_DIFF_EASY       : natural := 41;
constant C_MENU_DIFF_NORMAL     : natural := 42;
constant C_MENU_DIFF_HARD       : natural := 43;
constant C_MENU_DIFF_HARDEST    : natural := 44;
constant C_MENU_COCKTAIL        : natural := 45;
constant C_MENU_DEMOSND         : natural := 46;
constant C_MENU_COINA_1C1C      : natural := 53;
constant C_MENU_COINA_1C2C      : natural := 54;
constant C_MENU_COINA_2C1C      : natural := 55;
constant C_MENU_COINA_FREE      : natural := 56;
constant C_MENU_COINB_1C1C      : natural := 58;
constant C_MENU_COINB_1C2C      : natural := 59;
constant C_MENU_COINB_2C1C      : natural := 60;
constant C_MENU_COINB_FREE      : natural := 61;

-- DIP switches (main clock domain), high active, bit numbering as in the MiSTer MRA
signal main_dip_sw            : std_logic_vector(15 downto 0);

-- ROM download from QNICE (QNICE clock domain, registered on the falling edge)
signal qnice_dn_addr          : std_logic_vector(24 downto 0);
signal qnice_dn_data          : std_logic_vector(7 downto 0);
signal qnice_dn_wr            : std_logic;

-- Native video from main.vhd
signal main_video_ce          : std_logic;
signal main_video_red         : std_logic_vector(7 downto 0);
signal main_video_green       : std_logic_vector(7 downto 0);
signal main_video_blue        : std_logic_vector(7 downto 0);
signal main_video_vs          : std_logic;
signal main_video_hs          : std_logic;
signal main_video_hblank      : std_logic;
signal main_video_vblank      : std_logic;
signal main_video_de          : std_logic;

-- Rotated video (vertical game on a horizontal screen) from the frame buffer
signal rot_video_data         : std_logic_vector(11 downto 0);  -- B & G & R colour indices
signal rot_video_red          : std_logic_vector(7 downto 0);
signal rot_video_green        : std_logic_vector(7 downto 0);
signal rot_video_blue         : std_logic_vector(7 downto 0);
signal fb_wr_data             : std_logic_vector(11 downto 0);
signal rot_video_vs           : std_logic;
signal rot_video_hs           : std_logic;
signal rot_video_hblank       : std_logic;
signal rot_video_vblank       : std_logic;
signal main_rotate            : std_logic;

-- screen_rotate (MiSTer) writes into a small BRAM frame buffer instead of DDRAM
signal ddram_addr             : std_logic_vector(28 downto 0);
signal ddram_data             : std_logic_vector(63 downto 0);
signal ddram_be               : std_logic_vector( 7 downto 0);
signal ddram_we               : std_logic;

-- The core's 16 colour intensities per channel (same table as C_TP84_COLOR in main.vhd). The
-- rotation frame buffer stores the 4-bit index per channel (12 bit per pixel) instead of the
-- 8-bit values, so that it fits twice (double buffering) into the BRAM.
type color_lut_t is array (0 to 15) of natural range 0 to 255;
constant C_TP84_COLOR : color_lut_t := (0, 14, 31, 45, 66, 80, 96, 111, 144, 158, 175, 190, 210, 225, 241, 255);

pure function color_to_index(c : std_logic_vector(7 downto 0)) return std_logic_vector is
begin
   for i in 0 to 15 loop
      if to_integer(unsigned(c)) = C_TP84_COLOR(i) then
         return std_logic_vector(to_unsigned(i, 4));
      end if;
   end loop;
   return "0000";
end function color_to_index;

pure function index_to_color(i : std_logic_vector(3 downto 0)) return std_logic_vector is
begin
   return std_logic_vector(to_unsigned(C_TP84_COLOR(to_integer(unsigned(i))), 8));
end function index_to_color;

-- Output timing of the rotated picture: 224 x 256 visible, centered in 320 x 256, 384 x 264 total.
-- This is exactly the frame period of the game (384 x 264 at 6.144 MHz = 60.6 Hz).
constant C_TP84_ROTATED : video_modes_t := (
   CLK_KHZ     => 6144,       -- 6.144 MHz pixel clock enable
   CLK_SEL     => "001",
   CEA_CTA_VIC => 0,
   ASPECT      => "01",
   PIXEL_REP   => '0',
   H_PIXELS    => 320,
   V_PIXELS    => 256,
   H_PULSE     => 28,
   H_BP        => 28,
   H_FP        => 8,
   V_PULSE     => 2,
   V_BP        => 5,
   V_FP        => 1,
   H_POL       => '1',
   V_POL       => '1'
);

begin

   hr_core_write_o      <= '0';
   hr_core_read_o       <= '0';
   hr_core_address_o    <= (others => '0');
   hr_core_writedata_o  <= (others => '0');
   hr_core_byteenable_o <= (others => '0');
   hr_core_burstcount_o <= (others => '0');

   -- Tristate all expansion port drivers that we can directly control
   -- @TODO: As soon as we support modules that can act as busmaster, we need to become more flexible here
   cart_ctrl_oe_o       <= '0';
   cart_addr_oe_o       <= '0';
   cart_data_oe_o       <= '0';

   -- Due to a bug in the R5/R6 boards, the cartridge port needs to be enabled for joystick port 2 to work 
   cart_en_o            <= '1';

   cart_reset_oe_o      <= '0';
   cart_game_oe_o       <= '0';
   cart_exrom_oe_o      <= '0';
   cart_nmi_oe_o        <= '0';
   cart_irq_oe_o        <= '0';
   cart_roml_oe_o       <= '0';
   cart_romh_oe_o       <= '0';

   -- Default values for all signals
   cart_phi2_o          <= '0';
   cart_reset_o         <= '1';
   cart_dotclock_o      <= '0';
   cart_game_o          <= '1';
   cart_exrom_o         <= '1';
   cart_nmi_o           <= '1';
   cart_irq_o           <= '1';
   cart_roml_o          <= '0';
   cart_romh_o          <= '0';
   cart_ba_o            <= '0';
   cart_rw_o            <= '0';
   cart_io1_o           <= '0';
   cart_io2_o           <= '0';
   cart_a_o             <= (others => '0');
   cart_d_o             <= (others => '0');

   main_joy_1_up_n_o    <= '1';
   main_joy_1_down_n_o  <= '1';
   main_joy_1_left_n_o  <= '1';
   main_joy_1_right_n_o <= '1';
   main_joy_1_fire_n_o  <= '1';
   main_joy_2_up_n_o    <= '1';
   main_joy_2_down_n_o  <= '1';
   main_joy_2_left_n_o  <= '1';
   main_joy_2_right_n_o <= '1';
   main_joy_2_fire_n_o  <= '1';


   -- MMCME2_ADV clock generators:
   --   @TODO YOURCORE:       54 MHz
   clk_gen : entity work.clk
      port map (
         sys_clk_i         => clk_i,           -- expects 100 MHz
         main_clk_o        => main_clk,        -- CORE's 54 MHz clock
         main_rst_o        => main_rst         -- CORE's reset, synchronized
      ); -- clk_gen

   main_clk_o  <= main_clk;
   main_rst_o  <= main_rst;
   video_clk_o <= main_clk;
   video_rst_o <= main_rst;

   ---------------------------------------------------------------------------------------------
   -- main_clk (MiSTer core's clock)
   ---------------------------------------------------------------------------------------------

   -- MEGA65's power led: By default, it is on and glows green when the MEGA65 is powered on.
   -- We switch it to blue when a long reset is detected and as long as the user keeps pressing the preset button
   main_power_led_o     <= '1';
   main_power_led_col_o <= x"0000FF" when main_reset_m2m_i else x"00FF00";

   -- main.vhd contains the actual MiSTer core
   i_main : entity work.main
      generic map (
         G_VDNUM              => C_VDNUM
      )
      port map (
         clk_main_i           => main_clk,
         reset_soft_i         => main_reset_core_i,
         reset_hard_i         => main_reset_m2m_i,
         pause_i              => main_pause_core_i,

         clk_main_speed_i     => CORE_CLK_SPEED,

         -- Video output: native Time Pilot '84 timing (256 x 224 visible, 6.144 MHz pixel clock enable)
         video_ce_o           => main_video_ce,
         video_ce_ovl_o       => video_ce_ovl_o,
         video_red_o          => main_video_red,
         video_green_o        => main_video_green,
         video_blue_o         => main_video_blue,
         video_vs_o           => main_video_vs,
         video_hs_o           => main_video_hs,
         video_hblank_o       => main_video_hblank,
         video_vblank_o       => main_video_vblank,

         -- audio output (pcm format, signed values)
         audio_left_o         => main_audio_left_o,
         audio_right_o        => main_audio_right_o,

         -- M2M Keyboard interface
         kb_key_num_i         => main_kb_key_num_i,
         kb_key_pressed_n_i   => main_kb_key_pressed_n_i,

         -- MEGA65 joysticks and paddles/mouse/potentiometers
         joy_1_up_n_i         => main_joy_1_up_n_i ,
         joy_1_down_n_i       => main_joy_1_down_n_i,
         joy_1_left_n_i       => main_joy_1_left_n_i,
         joy_1_right_n_i      => main_joy_1_right_n_i,
         joy_1_fire_n_i       => main_joy_1_fire_n_i,

         joy_2_up_n_i         => main_joy_2_up_n_i,
         joy_2_down_n_i       => main_joy_2_down_n_i,
         joy_2_left_n_i       => main_joy_2_left_n_i,
         joy_2_right_n_i      => main_joy_2_right_n_i,
         joy_2_fire_n_i       => main_joy_2_fire_n_i,

         pot1_x_i             => main_pot1_x_i,
         pot1_y_i             => main_pot1_y_i,
         pot2_x_i             => main_pot2_x_i,
         pot2_y_i             => main_pot2_y_i,

         dip_sw_i             => main_dip_sw,

         -- ROM download: QNICE clock domain
         dn_clk_i             => qnice_clk_i,
         dn_addr_i            => qnice_dn_addr,
         dn_data_i            => qnice_dn_data,
         dn_wr_i              => qnice_dn_wr
      ); -- i_main

   ---------------------------------------------------------------------------------------------
   -- DIP switches (bit layout of the MiSTer MRA "Time Pilot '84 (Set 1)")
   ---------------------------------------------------------------------------------------------

   -- bits 0..3: coin slot A, bits 4..7: coin slot B
   main_dip_sw(3 downto 0)  <= x"1" when main_osm_control_i(C_MENU_COINA_1C2C) = '1' else
                               x"7" when main_osm_control_i(C_MENU_COINA_2C1C) = '1' else
                               x"F" when main_osm_control_i(C_MENU_COINA_FREE) = '1' else
                               x"0";
   main_dip_sw(7 downto 4)  <= x"1" when main_osm_control_i(C_MENU_COINB_1C2C) = '1' else
                               x"7" when main_osm_control_i(C_MENU_COINB_2C1C) = '1' else
                               x"F" when main_osm_control_i(C_MENU_COINB_FREE) = '1' else
                               x"0";
   -- bits 8..9: lives 2, 3, 5, 7
   main_dip_sw(9 downto 8)  <= "00" when main_osm_control_i(C_MENU_LIVES_2) = '1' else
                               "10" when main_osm_control_i(C_MENU_LIVES_5) = '1' else
                               "11" when main_osm_control_i(C_MENU_LIVES_7) = '1' else
                               "01";
   -- bit 10: 0 = cocktail, 1 = upright
   main_dip_sw(10)          <= not main_osm_control_i(C_MENU_COCKTAIL);
   -- bits 11..12: bonus life
   main_dip_sw(12 downto 11)<= "01" when main_osm_control_i(C_MENU_BONUS_20) = '1' else
                               "10" when main_osm_control_i(C_MENU_BONUS_30) = '1' else
                               "11" when main_osm_control_i(C_MENU_BONUS_40) = '1' else
                               "00";
   -- bits 13..14: difficulty
   main_dip_sw(14 downto 13)<= "00" when main_osm_control_i(C_MENU_DIFF_EASY)    = '1' else
                               "10" when main_osm_control_i(C_MENU_DIFF_HARD)    = '1' else
                               "11" when main_osm_control_i(C_MENU_DIFF_HARDEST) = '1' else
                               "01";
   -- bit 15: attract mode sound
   main_dip_sw(15)          <= main_osm_control_i(C_MENU_DEMOSND);

   ---------------------------------------------------------------------------------------------
   -- Video: Time Pilot '84 is a vertical game. "Rotate screen" (default) turns the picture by
   -- 90 degrees using MiSTer's screen_rotate and a BRAM frame buffer, otherwise the native
   -- (sideways) picture is output, e.g. for a rotated CRT.
   ---------------------------------------------------------------------------------------------

   main_rotate  <= main_osm_control_i(C_MENU_ROTATE);
   main_video_de <= not (main_video_hblank or main_video_vblank);

   i_screen_rotate : entity work.screen_rotate
      port map (
         CLK_VIDEO      => main_clk,
         CE_PIXEL       => main_video_ce,
         VGA_R          => main_video_red,
         VGA_G          => main_video_green,
         VGA_B          => main_video_blue,
         VGA_HS         => main_video_hs,
         VGA_VS         => main_video_vs,
         VGA_DE         => main_video_de,
         rotate_ccw     => '0',
         no_rotate      => '0',
         flip           => '0',
         video_rotated  => open,
         FB_EN          => open,
         FB_FORMAT      => open,
         FB_WIDTH       => open,
         FB_HEIGHT      => open,
         FB_BASE        => open,
         FB_STRIDE      => open,
         FB_VBL         => '0',
         FB_LL          => '0',
         DDRAM_CLK      => open,
         DDRAM_BUSY     => '0',
         DDRAM_BURSTCNT => open,
         DDRAM_ADDR     => ddram_addr,
         DDRAM_DIN      => ddram_data,
         DDRAM_BE       => ddram_be,
         DDRAM_WE       => ddram_we,
         DDRAM_RD       => open
      ); -- i_screen_rotate

   -- screen_rotate writes {B,G,R} (8 bit each) as 64-bit words of two pixels; DDRAM_BE(7) selects
   -- the upper pixel. 224 * 256 = 57344 pixels per frame, so 16 address bits per buffer.
   fb_wr_data <= color_to_index(ddram_data(23 downto 16)) &   -- blue
                 color_to_index(ddram_data(15 downto  8)) &   -- green
                 color_to_index(ddram_data( 7 downto  0));    -- red

   -- Double-buffered and genlocked to the game: no diagonal tearing (see frame_buffer.vhd)
   i_frame_buffer : entity work.frame_buffer
      generic map (
         G_ADDR_WIDTH => 16,
         G_H_LEFT     => 48,                     -- (320 - 224) / 2
         G_H_RIGHT    => 48 + 224,
         G_VIDEO_MODE => C_TP84_ROTATED
      )
      port map (
         clk_i            => main_clk,
         ce_i             => main_video_ce,
         core_vs_i        => main_video_vs,
         wr_addr_i        => ddram_addr(14 downto 0) & ddram_be(7),
         wr_data_i        => fb_wr_data,
         wr_en_i          => ddram_we,
         video_data_o     => rot_video_data,
         video_vs_o       => rot_video_vs,
         video_hs_o       => rot_video_hs,
         video_hblank_o   => rot_video_hblank,
         video_vblank_o   => rot_video_vblank
      ); -- i_frame_buffer

   rot_video_blue  <= index_to_color(rot_video_data(11 downto 8));
   rot_video_green <= index_to_color(rot_video_data( 7 downto 4));
   rot_video_red   <= index_to_color(rot_video_data( 3 downto 0));

   video_ce_o     <= main_video_ce;
   video_red_o    <= rot_video_red    when main_rotate = '1' else main_video_red;
   video_green_o  <= rot_video_green  when main_rotate = '1' else main_video_green;
   video_blue_o   <= rot_video_blue   when main_rotate = '1' else main_video_blue;
   video_vs_o     <= rot_video_vs     when main_rotate = '1' else main_video_vs;
   video_hs_o     <= rot_video_hs     when main_rotate = '1' else main_video_hs;
   video_hblank_o <= rot_video_hblank when main_rotate = '1' else main_video_hblank;
   video_vblank_o <= rot_video_vblank when main_rotate = '1' else main_video_vblank;

   ---------------------------------------------------------------------------------------------
   -- Audio and video settings (QNICE clock domain)
   ---------------------------------------------------------------------------------------------

   -- Due to a discussion on the MEGA65 discord (https://discord.com/channels/719326990221574164/794775503818588200/1039457688020586507)
   -- we decided to choose a naming convention for the PAL modes that might be more intuitive for the end users than it is
   -- for the programmers: "4:3" means "meant to be run on a 4:3 monitor", "5:4 on a 5:4 monitor".
   -- The technical reality is though, that in our "5:4" mode we are actually doing a 4/3 aspect ratio adjustment
   -- while in the 4:3 mode we are outputting a 5:4 image. This is kind of odd, but it seemed that our 4/3 aspect ratio
   -- adjusted image looks best on a 5:4 monitor and the other way round.
   -- Not sure if this will stay forever or if we will come up with a better naming convention.
   qnice_video_mode_o <= C_VIDEO_SVGA_800_60   when qnice_osm_control_i(C_MENU_SVGA_800_60)    = '1' else
                         C_VIDEO_HDMI_720_5994 when qnice_osm_control_i(C_MENU_HDMI_720_5994)  = '1' else
                         C_VIDEO_HDMI_640_60   when qnice_osm_control_i(C_MENU_HDMI_640_60)    = '1' else
                         C_VIDEO_HDMI_5_4_50   when qnice_osm_control_i(C_MENU_HDMI_5_4_50)    = '1' else
                         C_VIDEO_HDMI_4_3_50   when qnice_osm_control_i(C_MENU_HDMI_4_3_50)    = '1' else
                         C_VIDEO_HDMI_16_9_60  when qnice_osm_control_i(C_MENU_HDMI_16_9_60)   = '1' else
                         C_VIDEO_HDMI_16_9_50;

   -- Use On-Screen-Menu selections to configure several audio and video settings
   -- Video and audio mode control
   qnice_dvi_o                <= '0';                                         -- 0=HDMI (with sound), 1=DVI (no sound)
   qnice_scandoubler_o        <= (not qnice_osm_control_i(C_MENU_VGA_15KHZHSVS)) and
                                 (not qnice_osm_control_i(C_MENU_VGA_15KHZCS));   -- scandoubler for standard VGA
   qnice_audio_mute_o         <= '0';                                         -- audio is not muted
   qnice_audio_filter_o       <= qnice_osm_control_i(C_MENU_IMPROVE_AUDIO);   -- 0 = raw audio, 1 = use filters from globals.vhd
   qnice_zoom_crop_o          <= qnice_osm_control_i(C_MENU_HDMI_ZOOM);       -- 0 = no zoom/crop
   qnice_hdmi_view_size_o     <= (others => '0');                             -- use the first cropped-view size
   
   -- These two signals are often used as a pair (i.e. both '1'), particularly when
   -- you want to run old analog cathode ray tube monitors or TVs (via SCART)
   -- If you want to provide your users a choice, then a good choice is:
   --    "Standard VGA":                     qnice_retro15kHz_o=0 and qnice_csync_o=0
   --    "Retro 15 kHz with HSync and VSync" qnice_retro15kHz_o=1 and qnice_csync_o=0
   --    "Retro 15 kHz with CSync"           qnice_retro15kHz_o=1 and qnice_csync_o=1
   qnice_retro15kHz_o         <= qnice_osm_control_i(C_MENU_VGA_15KHZHSVS) or qnice_osm_control_i(C_MENU_VGA_15KHZCS);
   qnice_csync_o              <= qnice_osm_control_i(C_MENU_VGA_15KHZCS);
   qnice_osm_cfg_scaling_o    <= (others => '1');

   -- ascal filters that are applied while processing the input
   -- 00 : Nearest Neighbour
   -- 01 : Bilinear
   -- 10 : Sharp Bilinear
   -- 11 : Bicubic
   qnice_ascal_mode_o         <= "00";

   -- If polyphase is '1' then the ascal filter mode is ignored and polyphase filters are used instead
   -- @TODO: Right now, the filters are hardcoded in the M2M framework, we need to make them changeable inside m2m-rom.asm
   qnice_ascal_polyphase_o    <= qnice_osm_control_i(C_MENU_CRT_EMULATION);

   -- ascal triple-buffering
   -- @TODO: Right now, the M2M framework only supports OFF, so do not touch until the framework is upgraded
   qnice_ascal_triplebuf_o    <= '0';

   -- Flip joystick ports (i.e. the joystick in port 2 is used as joystick 1 and vice versa)
   qnice_flip_joyports_o      <= '0';

   ---------------------------------------------------------------------------------------------
   -- Core specific device handling (QNICE clock domain)
   ---------------------------------------------------------------------------------------------

   core_specific_devices : process(all)
   begin
      -- make sure that this is x"EEEE" by default and avoid a register here by having this default value
      qnice_dev_data_o     <= x"EEEE";
      qnice_dev_wait_o     <= '0';

      case qnice_dev_id_i is

         -- Time Pilot '84 ROMs: write only (the core's ROMs are not readable by QNICE)
         when C_DEV_TP84_ROMS =>
            qnice_dev_data_o <= x"0000";

         when others => null;
      end case;
   end process core_specific_devices;

   ---------------------------------------------------------------------------------------------
   -- ROM download: QNICE writes the ROM file byte by byte into device C_DEV_TP84_ROMS.
   -- The 28-bit QNICE device address (4k window * 4096 + offset) is the MiSTer ioctl_addr.
   -- QNICE drives its bus for the falling edge, so we register it there; the core's ROMs
   -- sample it with the rising edge of qnice_clk_i (port B of dpram_dc).
   ---------------------------------------------------------------------------------------------

   p_rom_download : process (qnice_clk_i)
   begin
      if falling_edge(qnice_clk_i) then
         qnice_dn_wr <= '0';
         if qnice_dev_id_i = C_DEV_TP84_ROMS and qnice_dev_ce_i = '1' and qnice_dev_we_i = '1' and
            qnice_dev_addr_i(27 downto 25) = "000" then
            qnice_dn_wr   <= '1';
            qnice_dn_addr <= qnice_dev_addr_i(24 downto 0);
            qnice_dn_data <= qnice_dev_data_i(7 downto 0);
         end if;
      end if;
   end process p_rom_download;

   -- Time Pilot '84 has no virtual drives
   main_drive_led_o     <= '0';
   main_drive_led_col_o <= x"00FF00";  -- 24-bit RGB value for the led

end architecture synthesis;
