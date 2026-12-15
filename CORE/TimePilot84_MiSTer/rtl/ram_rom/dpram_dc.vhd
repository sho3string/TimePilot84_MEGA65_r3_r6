----------------------------------------------------------------------------------
-- Time Pilot '84 for MEGA65
--
-- Vendor-neutral replacement for the Altera altsyncram based dpram_dc.vhd of the
-- MiSTer core: a true dual-port, dual-clock RAM that Vivado infers as block RAM.
-- Same entity name, generics and ports as the original, so the MiSTer RTL that
-- instantiates it is unchanged.
--
-- Behaviour matches the original configuration: registered address, unregistered
-- output (i.e. one clock of read latency), read-first on both ports.
-- Byte enables are not used by the Time Pilot '84 core and are ignored.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dpram_dc is
   generic (
      init_file     : string  := " ";
      widthad_a     : natural;
      width_a       : natural := 8;
      outdata_reg_a : string  := "UNREGISTERED";
      outdata_reg_b : string  := "UNREGISTERED"
   );
   port (
      address_a : in  std_logic_vector(widthad_a-1 downto 0);
      address_b : in  std_logic_vector(widthad_a-1 downto 0) := (others => '0');
      clock_a   : in  std_logic;
      clock_b   : in  std_logic;
      data_a    : in  std_logic_vector(width_a-1 downto 0) := (others => '0');
      data_b    : in  std_logic_vector(width_a-1 downto 0) := (others => '0');
      wren_a    : in  std_logic := '0';
      wren_b    : in  std_logic := '0';
      byteena_a : in  std_logic_vector(width_a/8-1 downto 0) := (others => '1');
      byteena_b : in  std_logic_vector(width_a/8-1 downto 0) := (others => '1');
      q_a       : out std_logic_vector(width_a-1 downto 0);
      q_b       : out std_logic_vector(width_a-1 downto 0)
   );
end dpram_dc;

architecture rtl of dpram_dc is

   type ram_t is array (0 to 2**widthad_a-1) of std_logic_vector(width_a-1 downto 0);
   shared variable ram : ram_t := (others => (others => '0'));

   attribute ram_style : string;
   attribute ram_style of ram : variable is "block";

begin

   p_port_a : process (clock_a)
   begin
      if rising_edge(clock_a) then
         q_a <= ram(to_integer(unsigned(address_a)));
         if wren_a = '1' then
            ram(to_integer(unsigned(address_a))) := data_a;
         end if;
      end if;
   end process p_port_a;

   p_port_b : process (clock_b)
   begin
      if rising_edge(clock_b) then
         q_b <= ram(to_integer(unsigned(address_b)));
         if wren_b = '1' then
            ram(to_integer(unsigned(address_b))) := data_b;
         end if;
      end if;
   end process p_port_b;

end architecture rtl;
