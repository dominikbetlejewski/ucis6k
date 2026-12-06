library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Snake: logika gry + wypisywanie planszy na OLED_Txt (8 x 21 znakow)
entity Snake_Game is
  generic (
    PERIOD_START : integer := 25000000;   -- krok weza co 250 ms
    PERIOD_MIN   : integer := 10000000;   -- najszybciej co 100 ms
    PERIOD_STEP  : integer := 1000000;    -- przyspieszenie po jablku
    OVER_WAIT    : integer := 8;          -- kroki blokady po przegranej
    REFRESH      : integer := 1000000 );  -- odswiezanie OLED co 10 ms
  port (
    clk       : in  std_logic;
    key_rdy   : in  std_logic;
    key_code  : in  std_logic_vector(7 downto 0);
    key_e0    : in  std_logic;
    key_f0    : in  std_logic;
    Goto00    : out std_logic;
    ASCII_WE  : out std_logic;
    ASCII     : out std_logic_vector(7 downto 0);
    score_o   : out std_logic_vector(7 downto 0);
    state_o   : out std_logic_vector(1 downto 0);
    head_r_o  : out integer range 0 to 5;
    head_c_o  : out integer range 0 to 20;
    apple_r_o : out integer range 0 to 5;
    apple_c_o : out integer range 0 to 20 );
end Snake_Game;

architecture RTL of Snake_Game is
  constant ROWS : integer := 6;
  constant COLS : integer := 21;

  type life_t   is array (0 to ROWS*COLS-1) of unsigned(7 downto 0);
  type state_t  is (S_START, S_GAME, S_OVER);
  type dstate_t is (D_WAIT, D_GOTO, D_WRITE);

  subtype line_t is string(1 to 21);
  constant T_HEAD  : line_t := "WYNIK        REK     ";
  constant T_START1: line_t := "        SNAKE        ";
  constant T_START2: line_t := "    SPACJA = START   ";
  constant T_START3: line_t := "  WASD LUB STRZALKI  ";
  constant T_OVER  : line_t := " KONIEC! SPACJA=NOWA ";
  constant T_WALL  : line_t := "=====================";

  -- gra
  signal state      : state_t := S_START;
  signal life       : life_t := (others => (others => '0'));
  signal len        : integer range 0 to ROWS*COLS := 3;
  signal hr, ar     : integer range 0 to ROWS-1 := 3;
  signal hc, ac     : integer range 0 to COLS-1 := 10;
  signal need_apple : std_logic := '0';
  signal dir, nxt   : std_logic_vector(1 downto 0) := "11";   -- 00 gora, 01 lewo, 10 dol, 11 prawo
  signal score, best : integer range 0 to 255 := 0;
  signal lfsr       : std_logic_vector(15 downto 0) := x"ACE1";
  signal kr_d       : std_logic := '0';
  signal newkey     : std_logic;
  signal period     : integer range 0 to PERIOD_START := PERIOD_START;
  signal tick_cnt   : integer range 0 to PERIOD_START := 0;
  signal tick       : std_logic := '0';
  signal wait_cnt   : integer range 0 to OVER_WAIT := 0;

  -- wyswietlanie
  signal dstate  : dstate_t := D_WAIT;
  signal ref_cnt : integer range 0 to REFRESH := 0;
  signal pos     : integer range 0 to 167 := 0;
  signal ch      : std_logic_vector(7 downto 0);

  function to_slv (n : integer) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(n, 8));
  end function;

  function txt (s : line_t; c : integer) return std_logic_vector is
  begin
    return to_slv(character'pos(s(c + 1)));
  end function;

  function digit (n, k : integer) return std_logic_vector is
  begin
    case k is
      when 0      => return to_slv(48 + n / 100);
      when 1      => return to_slv(48 + (n / 10) mod 10);
      when others => return to_slv(48 + n mod 10);
    end case;
  end function;
begin
  newkey <= key_rdy and not kr_d and not key_f0;

  process (clk)
    variable d       : std_logic_vector(1 downto 0);
    variable is_move : std_logic;
    variable is_go   : std_logic;
    variable nr, nc  : integer;
    variable idx     : integer;
    variable eat     : boolean;
    variable cr, cc  : integer;
  begin
    if rising_edge(clk) then
      kr_d <= key_rdy;
      lfsr <= lfsr(14 downto 0) & (lfsr(15) xor lfsr(13) xor lfsr(12) xor lfsr(10));

      if tick_cnt >= period - 1 then
        tick_cnt <= 0;  tick <= '1';
      else
        tick_cnt <= tick_cnt + 1;  tick <= '0';
      end if;

      -- co oznacza wcisniety klawisz
      d := "00";  is_move := '0';  is_go := '0';
      if key_e0 = '0' then
        case key_code is
          when x"1D" => d := "00"; is_move := '1';
          when x"1C" => d := "01"; is_move := '1';
          when x"1B" => d := "10"; is_move := '1';
          when x"23" => d := "11"; is_move := '1';
          when x"29" | x"5A" => is_go := '1';
          when others => null;
        end case;
      else
        case key_code is
          when x"75" => d := "00"; is_move := '1';
          when x"6B" => d := "01"; is_move := '1';
          when x"72" => d := "10"; is_move := '1';
          when x"74" => d := "11"; is_move := '1';
          when others => null;
        end case;
      end if;

      -- losowanie jablka na wolnym polu
      if need_apple = '1' then
        cr := to_integer(unsigned(lfsr(2 downto 0)));
        cc := to_integer(unsigned(lfsr(7 downto 3)));
        if cr < ROWS and cc < COLS then
          if life(cr*COLS + cc) = 0 then
            ar <= cr;  ac <= cc;  need_apple <= '0';
          end if;
        end if;
      end if;

      case state is
        when S_START | S_OVER =>
          if state = S_OVER and tick = '1' and wait_cnt < OVER_WAIT then
            wait_cnt <= wait_cnt + 1;
          end if;
          if newkey = '1' and is_go = '1' and (state = S_START or wait_cnt = OVER_WAIT) then
            for i in 0 to ROWS*COLS-1 loop
              life(i) <= (others => '0');
            end loop;
            life(3*COLS + 8)  <= to_unsigned(1, 8);
            life(3*COLS + 9)  <= to_unsigned(2, 8);
            life(3*COLS + 10) <= to_unsigned(3, 8);
            len <= 3;  hr <= 3;  hc <= 10;
            dir <= "11";  nxt <= "11";
            score <= 0;
            period <= PERIOD_START;
            need_apple <= '1';
            state <= S_GAME;
          end if;

        when S_GAME =>
          if newkey = '1' and is_move = '1' and d /= (dir xor "10") then
            nxt <= d;
          end if;

          if tick = '1' then
            dir <= nxt;
            case nxt is
              when "00"   => nr := hr - 1;  nc := hc;
              when "01"   => nr := hr;      nc := hc - 1;
              when "10"   => nr := hr + 1;  nc := hc;
              when others => nr := hr;      nc := hc + 1;
            end case;

            if nr < 0 or nr >= ROWS or nc < 0 or nc >= COLS then
              state <= S_OVER;  wait_cnt <= 0;
              if score > best then best <= score; end if;
            else
              idx := nr*COLS + nc;
              eat := (need_apple = '0' and nr = ar and nc = ac);
              if (not eat) and life(idx) > 1 then
                state <= S_OVER;  wait_cnt <= 0;
                if score > best then best <= score; end if;
              else
                if eat then
                  len        <= len + 1;
                  life(idx)  <= to_unsigned(len + 1, 8);
                  score      <= score + 1;
                  need_apple <= '1';
                  if period > PERIOD_MIN then period <= period - PERIOD_STEP; end if;
                else
                  for i in 0 to ROWS*COLS-1 loop
                    if life(i) > 0 then life(i) <= life(i) - 1; end if;
                  end loop;
                  life(idx) <= to_unsigned(len, 8);
                end if;
                hr <= nr;  hc <= nc;
              end if;
            end if;
          end if;
      end case;
    end if;
  end process;

  -- co 10 ms: Goto00 i 167 znakow po kolei (bez ostatniego, zeby nie bylo scrolla)
  process (clk)
  begin
    if rising_edge(clk) then
      case dstate is
        when D_WAIT =>
          if ref_cnt = REFRESH - 1 then ref_cnt <= 0; dstate <= D_GOTO;
          else ref_cnt <= ref_cnt + 1; end if;
        when D_GOTO =>
          pos <= 0;  dstate <= D_WRITE;
        when D_WRITE =>
          if pos = 166 then dstate <= D_WAIT; else pos <= pos + 1; end if;
      end case;
    end if;
  end process;

  Goto00   <= '1' when dstate = D_GOTO  else '0';
  ASCII_WE <= '1' when dstate = D_WRITE else '0';
  ASCII    <= ch;

  -- jaki znak stoi na pozycji pos
  process (pos, state, life, len, ar, ac, score, best)
    variable r, c, i : integer;
  begin
    r := pos / COLS;
    c := pos mod COLS;
    ch <= to_slv(32);

    if r = 0 then
      if    c >= 6  and c <= 8  then ch <= digit(score, c - 6);
      elsif c >= 17 and c <= 19 then ch <= digit(best, c - 17);
      else  ch <= txt(T_HEAD, c);
      end if;

    elsif r = 7 then
      if state = S_OVER then ch <= txt(T_OVER, c); else ch <= txt(T_WALL, c); end if;

    elsif state = S_START then
      if    r = 2 then ch <= txt(T_START1, c);
      elsif r = 3 then ch <= txt(T_START2, c);
      elsif r = 4 then ch <= txt(T_START3, c);
      end if;

    else
      i := (r - 1) * COLS + c;
      if life(i) = len then
        if state = S_OVER then ch <= to_slv(character'pos('X')); else ch <= to_slv(character'pos('O')); end if;
      elsif life(i) /= 0 then
        ch <= to_slv(character'pos('o'));
      elsif r - 1 = ar and c = ac then
        ch <= to_slv(character'pos('*'));
      end if;
    end if;
  end process;

  with state select state_o <=
    "00" when S_START,
    "01" when S_GAME,
    "10" when S_OVER;

  score_o   <= std_logic_vector(to_unsigned(score, 8));
  head_r_o  <= hr;
  head_c_o  <= hc;
  apple_r_o <= ar;
  apple_c_o <= ac;
end RTL;
