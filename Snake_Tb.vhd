library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use STD.TEXTIO.ALL;

-- Testbench Snake, miesci sie w domyslnych 1000 ns symulacji (wystarczy "Run").
-- Zegar w tescie jest przyspieszony (100 ps zamiast 10 ns), zeby OLED zdazyl sie odswiezyc.
-- Zapisy do wyswietlacza zbierane sa do tablicy 8x21 i wypisywane w konsoli Tcl.
entity Snake_Tb is
end Snake_Tb;

architecture Sim of Snake_Tb is
  constant STEP : time := 40 ns;     -- krok weza = 400 taktow zegara testowego

  type screen_t is array (0 to 7) of string(1 to 21);

  signal clk      : std_logic := '0';
  signal key_rdy  : std_logic := '0';
  signal key_code : std_logic_vector(7 downto 0) := x"00";
  signal key_f0   : std_logic := '0';
  signal g00, we  : std_logic;
  signal asc      : std_logic_vector(7 downto 0);
  signal score_o  : std_logic_vector(7 downto 0);
  signal state_o  : std_logic_vector(1 downto 0);
  signal head_r, apple_r : integer range 0 to 5;
  signal head_c, apple_c : integer range 0 to 20;

  signal screen     : screen_t := (others => (1 to 21 => ' '));
  signal frame_done : std_logic := '0';
begin
  clk <= not clk after 50 ps;

  UUT : entity work.Snake_Game
    generic map (PERIOD => 400, REFRESH => 100)
    port map (clk => clk, key_rdy => key_rdy, key_f0 => key_f0, key_code => key_code,
              Goto00 => g00, ASCII_WE => we, ASCII => asc,
              score_o => score_o, state_o => state_o,
              head_r_o => head_r, head_c_o => head_c, apple_r_o => apple_r, apple_c_o => apple_c);

  -- "wyswietlacz": Goto00 zeruje kursor, kazdy zapis wpisuje znak i przesuwa kursor
  process (clk)
    variable p : integer range 0 to 167 := 0;
  begin
    if rising_edge(clk) then
      frame_done <= '0';
      if g00 = '1' then
        p := 0;
      elsif we = '1' then
        screen(p / 21)(p mod 21 + 1) <= character'val(to_integer(unsigned(asc(6 downto 0))));
        if p = 166 then frame_done <= '1'; else p := p + 1; end if;
      end if;
    end if;
  end process;

  process
    procedure tap (code : in std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      key_code <= code;  key_f0 <= '0';  key_rdy <= '1';
      wait until falling_edge(clk);
      key_rdy <= '0';
      wait for 1 ns;
      key_f0 <= '1';  key_rdy <= '1';
      wait until falling_edge(clk);
      key_rdy <= '0';  key_f0 <= '0';
    end procedure;

    procedure show (title : in string) is
      variable l : line;
    begin
      wait until frame_done = '1' for 100 ns;
      if frame_done /= '1' then
        report "UWAGA: ekran nie dostal danych (Goto00 / ASCII_WE nie dzialaja)" severity warning;
      end if;
      write(l, "---- " & title & "  (t = " & time'image(now) & ") ----");  writeline(output, l);
      for r in 0 to 7 loop
        write(l, "|" & screen(r) & "|");  writeline(output, l);
      end loop;
    end procedure;

    variable shots : integer := 0;
    variable last  : std_logic_vector(7 downto 0) := x"00";
  begin
    report "Snake_Tb: start symulacji";
    wait for 5 ns;
    show("ekran startowy");

    tap(x"29");                                  -- spacja = start
    tap(x"1C");                                  -- A przy ruchu w prawo: ignorowane
    wait for 2 * STEP;
    assert state_o = "01" report "BLAD: zawrocenie przerwalo gre" severity error;
    show("wezyk jedzie w prawo");

    while state_o = "01" and now < 300 ns loop   -- autopilot: do jablka, najpierw pionowo
      wait for STEP;
      if score_o /= last then
        last := score_o;
        if shots < 2 then show("zjedzone jablko"); shots := shots + 1; end if;
      end if;
      if    head_r < apple_r then tap(x"1B");
      elsif head_r > apple_r then tap(x"1D");
      elsif head_c < apple_c then tap(x"23");
      elsif head_c > apple_c then tap(x"1C");
      end if;
    end loop;

    if state_o = "01" then                       -- jesli zyje, rozbij o sciane
      tap(x"1D");
      wait until state_o = "10" for 8 * STEP;
    end if;
    assert state_o = "10" report "BLAD: nie doszlo do konca gry" severity error;
    show("koniec gry");

    wait for STEP;
    tap(x"29");                                  -- nowa gra
    wait for STEP;
    assert state_o = "01" report "BLAD: nowa gra sie nie zaczela" severity error;
    assert score_o = x"00" report "BLAD: wynik sie nie wyzerowal" severity error;
    show("nowa gra");

    report "=== KONIEC SYMULACJI ===  t = " & time'image(now);
    wait;
  end process;
end Sim;
