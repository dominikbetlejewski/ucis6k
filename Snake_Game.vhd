library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Snake: logika gry i wypisywanie planszy na OLED_Txt (8 linii x 21 znakow)
entity Snake_Game is
  generic (
    PERIOD  : integer := 25000000;     -- krok weza co 250 ms
    REFRESH : integer := 1000000 );    -- odswiezanie OLED co 10 ms
  port (
    clk       : in  std_logic;
    key_rdy   : in  std_logic;
    key_f0    : in  std_logic;
    key_code  : in  std_logic_vector(7 downto 0);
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
  constant ROWS   : integer := 6;      -- pole gry: 6 wierszy x 21 kolumn
  constant COLS   : integer := 21;
  constant MAXLEN : integer := 20;     -- maksymalna dlugosc weza

  type state_t  is (S_START, S_GAME, S_OVER);
  type dstate_t is (D_WAIT, D_GOTO, D_WRITE);
  type rows_t   is array (0 to MAXLEN-1) of integer range 0 to ROWS-1;
  type cols_t   is array (0 to MAXLEN-1) of integer range 0 to COLS-1;

  subtype line_t is string(1 to 21);
  constant T_HEAD  : line_t := "WYNIK:               ";
  constant T_START : line_t := "SPACJA=START  WASD   ";
  constant T_WALL  : line_t := "=====================";
  constant T_OVER  : line_t := " KONIEC! SPACJA=NOWA ";

  signal state : state_t := S_START;
  signal sr    : rows_t := (others => 0);        -- wiersze segmentow weza (0 = glowa)
  signal sc    : cols_t := (others => 0);        -- kolumny segmentow weza
  signal len   : integer range 3 to MAXLEN := 3; -- dlugosc weza
  signal dir   : integer range 0 to 3 := 3;      -- kierunek: 0 gora, 1 lewo, 2 dol, 3 prawo
  signal moved : integer range 0 to 3 := 3;      -- kierunek ostatniego kroku
  signal ar    : integer range 0 to ROWS-1 := 0; -- jablko
  signal ac    : integer range 0 to COLS-1 := 0;

  signal lfsr     : std_logic_vector(15 downto 0) := x"ACE1";
  signal rnd_r    : integer range 0 to ROWS-1;
  signal rnd_c    : integer range 0 to COLS-1;
  signal kr_d     : std_logic := '0';
  signal newkey   : std_logic;
  signal tick_cnt : integer range 0 to PERIOD := 0;

  signal dstate  : dstate_t := D_WAIT;
  signal ref_cnt : integer range 0 to REFRESH := 0;
  signal pos     : integer range 0 to 167 := 0;  -- numer znaku na ekranie (8 x 21)
  signal ch      : std_logic_vector(7 downto 0);

  function to_slv (n : integer) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(n, 8));
  end function;

  function txt (s : line_t; c : integer) return std_logic_vector is
  begin
    return to_slv(character'pos(s(c + 1)));
  end function;

  function digit (n, k : integer) return std_logic_vector is   -- k-ta cyfra liczby (0 setki)
  begin
    case k is
      when 0      => return to_slv(48 + n / 100);
      when 1      => return to_slv(48 + (n / 10) mod 10);
      when others => return to_slv(48 + n mod 10);
    end case;
  end function;
begin
  newkey <= key_rdy and not kr_d and not key_f0;      -- nowe nacisniecie klawisza
  rnd_r  <= to_integer(unsigned(lfsr(7 downto 5))) mod ROWS;
  rnd_c  <= to_integer(unsigned(lfsr(4 downto 0))) mod COLS;

  ---------------- gra ----------------
  process (clk)
    variable nr, nc : integer;
    variable hit    : boolean;
  begin
    if rising_edge(clk) then
      kr_d     <= key_rdy;
      lfsr     <= lfsr(14 downto 0) & (lfsr(15) xor lfsr(13) xor lfsr(12) xor lfsr(10));
      tick_cnt <= tick_cnt + 1;

      -- klawisze: WASD zmienia kierunek (bez zawracania), spacja/Enter startuje gre
      if newkey = '1' then
        case key_code is
          when x"1D" => if moved /= 2 then dir <= 0; end if;
          when x"1C" => if moved /= 3 then dir <= 1; end if;
          when x"1B" => if moved /= 0 then dir <= 2; end if;
          when x"23" => if moved /= 1 then dir <= 3; end if;
          when x"29" | x"5A" =>
            if state /= S_GAME then
              state <= S_GAME;  len <= 3;  dir <= 3;  moved <= 3;
              sr(0) <= 3;  sc(0) <= 10;
              sr(1) <= 3;  sc(1) <= 9;
              sr(2) <= 3;  sc(2) <= 8;
              ar <= rnd_r;  ac <= rnd_c;
            end if;
          when others => null;
        end case;
      end if;

      -- krok weza
      if tick_cnt = PERIOD - 1 then
        tick_cnt <= 0;
        if state = S_GAME then
          moved <= dir;
          nr := sr(0);  nc := sc(0);
          case dir is
            when 0      => nr := nr - 1;
            when 1      => nc := nc - 1;
            when 2      => nr := nr + 1;
            when others => nc := nc + 1;
          end case;

          hit := nr < 0 or nr >= ROWS or nc < 0 or nc >= COLS;   -- sciana
          for i in 0 to MAXLEN-1 loop                              -- wlasne cialo
            if i < len and sr(i) = nr and sc(i) = nc then hit := true; end if;
          end loop;

          if hit then
            state <= S_OVER;
          else
            for i in MAXLEN-1 downto 1 loop          -- cialo idzie za glowa
              sr(i) <= sr(i-1);  sc(i) <= sc(i-1);
            end loop;
            sr(0) <= nr;  sc(0) <= nc;               -- nowa glowa
            if nr = ar and nc = ac then              -- jablko zjedzone
              if len < MAXLEN then len <= len + 1; end if;
              ar <= rnd_r;  ac <= rnd_c;
            end if;
          end if;
        end if;
      end if;
    end if;
  end process;

  ---------------- wyswietlanie: Goto00 i 167 znakow co 10 ms ----------------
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

  -- jaki znak stoi na pozycji pos (przy kilku przypisaniach wygrywa ostatnie)
  process (pos, state, len, sr, sc, ar, ac)
    variable r, c : integer;
  begin
    r := pos / COLS;
    c := pos mod COLS;
    ch <= to_slv(32);

    if r = 0 then
      if c >= 7 and c <= 9 then ch <= digit(len - 3, c - 7);
      else ch <= txt(T_HEAD, c); end if;

    elsif r = 7 then
      if    state = S_START then ch <= txt(T_START, c);
      elsif state = S_OVER  then ch <= txt(T_OVER, c);
      else                       ch <= txt(T_WALL, c); end if;

    elsif state /= S_START then
      if r - 1 = ar and c = ac then ch <= to_slv(character'pos('*')); end if;
      for i in MAXLEN-1 downto 0 loop
        if i < len and sr(i) = r - 1 and sc(i) = c then
          if i = 0 then ch <= to_slv(character'pos('O'));
          else          ch <= to_slv(character'pos('o')); end if;
        end if;
      end loop;
    end if;
  end process;

  with state select state_o <=
    "00" when S_START,
    "01" when S_GAME,
    "10" when S_OVER;

  score_o   <= to_slv(len - 3);
  head_r_o  <= sr(0);
  head_c_o  <= sc(0);
  apple_r_o <= ar;
  apple_c_o <= ac;
end RTL;
