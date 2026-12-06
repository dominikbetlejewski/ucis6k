library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;

entity Top_Snake is
  port (
    CLK_100MHz_P : in    std_logic;
    CLK_100MHz_N : in    std_logic;
    PS2A_Clk     : in    std_logic;
    PS2A_Data    : in    std_logic;
    LED          : out   std_logic_vector(7 downto 0);
    OLED_SDA     : inout std_logic;
    OLED_SCL     : inout std_logic );
end Top_Snake;

architecture RTL of Top_Snake is
  signal clk_buf, Clk    : std_logic;
  signal Key_Code        : std_logic_vector(7 downto 0);
  signal E0, F0, Key_Rdy : std_logic;
  signal Goto00, ASCII_WE : std_logic;
  signal ASCII           : std_logic_vector(7 downto 0);
begin
  IBUF_CLK : IBUFDS port map (I => CLK_100MHz_P, IB => CLK_100MHz_N, O => clk_buf);
  BUF_CLK  : BUFG   port map (I => clk_buf, O => Clk);

  KBD : entity work.PS2_Kbd
    port map (Clk_100MHz => Clk, Key_Code => Key_Code, E0 => E0, F0 => F0,
              Key_Rdy => Key_Rdy, PS2_Clk => PS2A_Clk, PS2_Data => PS2A_Data);

  GAME : entity work.Snake_Game
    port map (clk => Clk, key_rdy => Key_Rdy, key_code => Key_Code, key_e0 => E0, key_f0 => F0,
              Goto00 => Goto00, ASCII_WE => ASCII_WE, ASCII => ASCII,
              score_o => LED, state_o => open,
              head_r_o => open, head_c_o => open, apple_r_o => open, apple_c_o => open);

  OLED : entity work.OLED_Txt
    port map (Clk_100MHz => Clk, Goto00 => Goto00, NewLine => '0', Home => '0',
              ASCII_WE => ASCII_WE, ASCII => ASCII,
              OLED_SDA => OLED_SDA, OLED_SCL => OLED_SCL);
end RTL;
