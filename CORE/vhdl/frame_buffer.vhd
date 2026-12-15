----------------------------------------------------------------------------------
-- Time Pilot '84 for MEGA65
--
-- Double-buffered, genlocked frame buffer for the rotated ("Rotate screen") output.
--
-- Based on the frame_buffer of the MiSTer2MEGA65 Gyruss port, extended with double
-- buffering: MiSTer's screen_rotate writes each game line as one COLUMN of the rotated
-- picture, while the output scans ROWS. With a single buffer the border between the old
-- and the new frame is therefore a diagonal line across the picture ("diagonal tearing",
-- visible on VGA and HDMI). Here the writer and the reader always use different buffers:
--
--    * The write buffer is switched at the start of the core's vertical sync, i.e. right
--      after a complete game frame has been written.
--    * At the same moment the output timing restarts at its first visible line and reads
--      the buffer that has just been completed. Both sides use the same clock enable and
--      the same frame length (384 x 264 = 101376 pixels), so the output is genlocked to
--      the game and always shows complete frames (one frame of latency).
--
-- To keep the BRAM usage the same as before (2 x 64K x 12 bit instead of 64K x 24 bit) the
-- buffer stores the 4-bit colour indices of the core (see mega65.vhd).
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.video_modes_pkg.all;

entity frame_buffer is
   generic (
      G_ADDR_WIDTH : natural;          -- address width of ONE buffer
      G_H_LEFT     : natural;
      G_H_RIGHT    : natural;
      G_VIDEO_MODE : video_modes_t
   );
   port (
      clk_i            : in  std_logic;
      ce_i             : in  std_logic;  -- pixel clock enable (same for writer and reader)
      core_vs_i        : in  std_logic;  -- vertical sync of the core (active high)

      -- Write port (from screen_rotate)
      wr_addr_i        : in  std_logic_vector(G_ADDR_WIDTH-1 downto 0);
      wr_data_i        : in  std_logic_vector(11 downto 0);  -- B & G & R colour indices
      wr_en_i          : in  std_logic;

      -- Video output (colour indices)
      video_data_o     : out std_logic_vector(11 downto 0);  -- B & G & R colour indices
      video_vs_o       : out std_logic;
      video_hs_o       : out std_logic;
      video_hblank_o   : out std_logic;
      video_vblank_o   : out std_logic
   );
end entity frame_buffer;

architecture synthesis of frame_buffer is

   constant C_H_TOTAL     : natural := G_VIDEO_MODE.H_PIXELS + G_VIDEO_MODE.H_FP +
                                       G_VIDEO_MODE.H_PULSE  + G_VIDEO_MODE.H_BP;
   constant C_V_TOTAL     : natural := G_VIDEO_MODE.V_PIXELS + G_VIDEO_MODE.V_FP +
                                       G_VIDEO_MODE.V_PULSE  + G_VIDEO_MODE.V_BP;
   constant C_H_SYNC_FROM : natural := G_VIDEO_MODE.H_PIXELS + G_VIDEO_MODE.H_FP;
   constant C_H_SYNC_TO   : natural := C_H_SYNC_FROM + G_VIDEO_MODE.H_PULSE;
   constant C_V_SYNC_FROM : natural := G_VIDEO_MODE.V_PIXELS + G_VIDEO_MODE.V_FP;
   constant C_V_SYNC_TO   : natural := C_V_SYNC_FROM + G_VIDEO_MODE.V_PULSE;

   signal core_vs_d       : std_logic := '0';
   signal frame_start     : std_logic;
   signal wr_buf          : std_logic := '0';
   signal rd_buf          : std_logic := '1';

   signal h_cnt           : natural range 0 to C_H_TOTAL - 1 := 0;
   signal v_cnt           : natural range 0 to C_V_TOTAL - 1 := 0;
   signal rd_addr         : unsigned(G_ADDR_WIDTH-1 downto 0) := (others => '0');
   signal rd_visible      : std_logic;

   signal ram_wr_addr     : std_logic_vector(G_ADDR_WIDTH downto 0);
   signal ram_rd_addr     : std_logic_vector(G_ADDR_WIDTH downto 0);
   signal ram_rd_data     : std_logic_vector(11 downto 0);

   signal hs_d            : std_logic := '0';
   signal vs_d            : std_logic := '0';
   signal hblank_d        : std_logic := '1';
   signal vblank_d        : std_logic := '1';
   signal visible_d       : std_logic := '0';

begin

   -- Start of a new game frame: rising edge of the core's vertical sync, sampled with ce_i
   -- (screen_rotate restarts its write address at the very same moment)
   frame_start <= ce_i and core_vs_i and not core_vs_d;

   p_sync : process (clk_i)
   begin
      if rising_edge(clk_i) then
         if ce_i = '1' then
            core_vs_d <= core_vs_i;
         end if;
         if frame_start = '1' then
            wr_buf <= not wr_buf;    -- write the next frame into the other buffer ...
            rd_buf <= wr_buf;        -- ... and display the one that has just been completed
         end if;
      end if;
   end process p_sync;

   ---------------------------------------------------------------------------------------------
   -- Output timing, restarted at every frame_start (genlock). Because both periods are equal,
   -- the restart coincides with the natural wrap-around once the two are in phase.
   ---------------------------------------------------------------------------------------------

   p_timing : process (clk_i)
   begin
      if rising_edge(clk_i) then
         if frame_start = '1' then
            h_cnt   <= 0;
            v_cnt   <= 0;
            rd_addr <= (others => '0');
         elsif ce_i = '1' then
            if rd_visible = '1' then
               rd_addr <= rd_addr + 1;
            end if;
            if h_cnt = C_H_TOTAL - 1 then
               h_cnt <= 0;
               if v_cnt = C_V_TOTAL - 1 then
                  v_cnt   <= 0;
                  rd_addr <= (others => '0');
               else
                  v_cnt <= v_cnt + 1;
               end if;
            else
               h_cnt <= h_cnt + 1;
            end if;
         end if;
      end if;
   end process p_timing;

   rd_visible <= '1' when h_cnt >= G_H_LEFT and h_cnt < G_H_RIGHT and v_cnt < G_VIDEO_MODE.V_PIXELS
                 else '0';

   ---------------------------------------------------------------------------------------------
   -- Two buffers in one true dual port RAM: the MSB of the address selects the buffer
   ---------------------------------------------------------------------------------------------

   ram_wr_addr <= wr_buf & wr_addr_i;
   ram_rd_addr <= rd_buf & std_logic_vector(rd_addr);

   i_tdp_ram : entity work.tdp_ram
      generic map (
         ADDR_WIDTH   => G_ADDR_WIDTH + 1,
         DATA_WIDTH   => 12,
         ROM_PRELOAD  => false,
         ROM_FILE     => "",
         ROM_FILE_HEX => false
      )
      port map (
         clock_a   => clk_i,
         clen_a    => '1',
         address_a => ram_wr_addr,
         data_a    => wr_data_i,
         wren_a    => wr_en_i,
         q_a       => open,

         clock_b   => clk_i,
         clen_b    => ce_i,
         address_b => ram_rd_addr,
         data_b    => (others => '0'),
         wren_b    => '0',
         q_b       => ram_rd_data
      ); -- i_tdp_ram

   -- Sync and blanking are delayed by one pixel so that they line up with the BRAM read data
   p_out : process (clk_i)
   begin
      if rising_edge(clk_i) then
         if ce_i = '1' then
            if h_cnt >= C_H_SYNC_FROM and h_cnt < C_H_SYNC_TO then
               hs_d <= '1';
            else
               hs_d <= '0';
            end if;
            if v_cnt >= C_V_SYNC_FROM and v_cnt < C_V_SYNC_TO then
               vs_d <= '1';
            else
               vs_d <= '0';
            end if;
            if h_cnt < G_VIDEO_MODE.H_PIXELS then
               hblank_d <= '0';
            else
               hblank_d <= '1';
            end if;
            if v_cnt < G_VIDEO_MODE.V_PIXELS then
               vblank_d <= '0';
            else
               vblank_d <= '1';
            end if;
            visible_d <= rd_visible;

            video_hs_o     <= hs_d;
            video_vs_o     <= vs_d;
            video_hblank_o <= hblank_d;
            video_vblank_o <= vblank_d;
            if visible_d = '1' then
               video_data_o <= ram_rd_data;
            else
               video_data_o <= (others => '0');   -- black border left and right
            end if;
         end if;
      end if;
   end process p_out;

end architecture synthesis;
