-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : dcf_decode unit testbench
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams
-- Copyright : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose:
-- Self-checking unit testbench for dcf_decode (the optional DCF77 extension).
-- dcf_decode_testbench runs dcf_decode on the captured signal, which only has
-- good minutes. This testbench generates DCF77 minutes itself, so that it can
-- also test bad ones, as dcf_symbols would deliver them:
--   - one wr pulse per second, with the bit on ba (and er if it was received badly);
--   - second 59 carries no pulse, so dcf_symbols reports it as the minute gap: wr with mm = '1';
--   - the bits sent during a minute give the time of the minute that starts at that gap.
-- After each gap it checks valid and the decoded time. See https://en.wikipedia.org/wiki/DCF77
-- Run it with: task dcf_decode_unit_testbench
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.util.all;

entity dcf_decode_unit_testbench is
  generic (clk_freq : frequency := SIM_CLK_FREQ);  -- simulation clock frequency
end entity dcf_decode_unit_testbench;

architecture sim of dcf_decode_unit_testbench is
  shared variable checks : checker;     -- counts the checks and failures (see util.vhd)

  constant clk_period : time := (1 sec) / (clk_freq / 1 Hz);

  -- a time and date as DCF77 sends it
  type dcf_time is record
    year, month, day, weekday, hour, minute : natural;  -- weekday: 1 = Monday ... 7 = Sunday
    summer                                  : boolean;  -- CEST rather than CET
  end record;

  subtype dcf_minute is std_logic_vector(0 to 58);  -- the bits of seconds 0 to 58

  -- encode: the 59 bits for a time. BCD digits are sent least significant bit first;
  -- bits 28, 35 and 58 are even parity over the minute, the hour and the date.
  function encode(t : dcf_time) return dcf_minute is
    variable v : dcf_minute := (others => '0');
    procedure put(first : natural; value : natural; tens_bits : natural) is
      variable ones  : unsigned(3 downto 0) := to_unsigned(value mod 10, 4);
      variable tens  : unsigned(3 downto 0) := to_unsigned(value / 10, 4);
    begin
      for k in 0 to 3 loop
        v(first + k) := ones(k);
      end loop;
      for k in 0 to tens_bits - 1 loop
        v(first + 4 + k) := tens(k);
      end loop;
    end procedure;
  begin
    v(17) := '1' when t.summer else '0';    -- CEST
    v(18) := '0' when t.summer else '1';    -- CET
    v(20) := '1';                           -- start of time: always 1
    put(21, t.minute, 3);
    v(28) := xor v(21 to 27);
    put(29, t.hour, 2);
    v(35) := xor v(29 to 34);
    put(36, t.day, 2);
    for k in 0 to 2 loop                    -- day of the week, least significant bit first
      v(42 + k) := to_unsigned(t.weekday, 3)(k);
    end loop;
    put(45, t.month, 1);
    put(50, t.year mod 100, 4);
    v(58) := xor v(36 to 57);
    return v;
  end function;

  -- bcd: a number as two BCD digits, (1) tens and (0) units, as dcf_decode outputs it
  function bcd(n : natural) return bcd_digit_vector is
    variable r : bcd_digit_vector(1 downto 0);
  begin
    r(1) := to_unsigned((n / 10) mod 10, 4);
    r(0) := to_unsigned(n mod 10, 4);
    return r;
  end function;

  function two(n : natural) return string is  -- n as two digits, e.g. "07"
  begin
    return integer'image(n / 10) & integer'image(n mod 10);
  end function;

  function image(t : dcf_time) return string is
  begin
    return "20" & two(t.year mod 100) & "-" & two(t.month) & "-" & two(t.day) & " "
      & two(t.hour) & ":" & two(t.minute);
  end function;

  function image(y, mo, d, h, mi : bcd_digit_vector) return string is
    function digits(v : bcd_digit_vector) return string is
    begin
      return integer'image(to_integer(v(1))) & integer'image(to_integer(v(0)));
    end function;
  begin
    return "20" & digits(y) & "-" & digits(mo) & "-" & digits(d) & " " & digits(h) & ":" & digits(mi);
  end function;

  signal clk  : std_logic := '0';
  signal rst  : std_logic := '0';
  signal wr   : std_logic := '0';       -- one pulse per second
  signal mm   : std_logic := '0';       -- minute marker (the gap at second 59)
  signal ba   : std_logic := '0';       -- the bit for this second
  signal er   : std_logic := '0';       -- this second was received badly
  signal done : boolean   := false;

  signal year, month, day, hour, minute : bcd_digit_vector(1 downto 0);
  signal valid                          : std_logic;
begin

  uut : entity work.dcf_decode
    generic map (clk_freq => clk_freq)
    port map (
      clk    => clk,
      rst    => rst,
      wr     => wr,
      mm     => mm,
      ba     => ba,
      er     => er,
      year   => year,
      month  => month,
      day    => day,
      hour   => hour,
      minute => minute,
      valid  => valid);

  clk_proc : process                    -- clock until the tests are done
  begin
    while not done loop
      clk <= '0';
      wait for clk_period / 2;
      clk <= '1';
      wait for clk_period / 2;
    end loop;
    wait;
  end process clk_proc;

  stim_proc : process
    -- one second: a wr pulse lasting one clock cycle, then a few idle cycles
    procedure second(b : std_logic; marker : std_logic := '0'; bad : std_logic := '0') is
    begin
      wait until rising_edge(clk);
      wr <= '1'; ba <= b; mm <= marker; er <= bad;
      wait until rising_edge(clk);
      wr <= '0'; ba <= '0'; mm <= '0'; er <= '0';
      for i in 1 to 8 loop
        wait until rising_edge(clk);
      end loop;
    end procedure;

    -- one minute: seconds 0 to 58 of t, then the minute gap. Optionally mark one second as
    -- received badly, flip one bit without correcting its parity, or leave one second out.
    procedure send(t : dcf_time; bad_second, flip_bit, skip_second : integer := -1) is
      variable v   : dcf_minute := encode(t);
      variable bad : std_logic;
    begin
      if flip_bit >= 0 then
        v(flip_bit) := not v(flip_bit);
      end if;
      for s in v'range loop
        bad := '1' when s = bad_second else '0';
        if s /= skip_second then
          second(v(s), bad => bad);
        end if;
      end loop;
      second('0', marker => '1');       -- second 59: no pulse, the minute gap
    end procedure;

    -- after a gap: valid should be '1' and the outputs t, or valid should be '0'
    procedure expect(t : dcf_time; what : string) is
    begin
      checks.check(valid = '1', what & ": valid is " & std_logic'image(valid) & ", expected '1'");
      if valid = '1' then
        checks.check(year = bcd(t.year mod 100) and month = bcd(t.month) and day = bcd(t.day)
                     and hour = bcd(t.hour) and minute = bcd(t.minute),
                     what & ": decoded " & image(year, month, day, hour, minute)
                     & ", expected " & image(t));
      end if;
    end procedure;

    procedure expect_invalid(what : string) is
    begin
      checks.check(valid = '0', what & ": valid is " & std_logic'image(valid) & ", expected '0'");
    end procedure;

    constant T1 : dcf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 20, minute => 51, summer => true);
    constant T2 : dcf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 20, minute => 52, summer => true);
    constant T3 : dcf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 20, minute => 53, summer => true);
    constant T4 : dcf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 20, minute => 54, summer => true);
    constant T5 : dcf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 20, minute => 55, summer => true);
    constant T6 : dcf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 20, minute => 56, summer => true);
    constant T7 : dcf_time := (year => 2026, month => 12, day => 31, weekday => 4, hour => 23, minute => 59, summer => false);
  begin
    rst <= '1';
    wait for 3 * clk_period;
    wait until rising_edge(clk);
    rst <= '0';

    -- reception starts part-way through a minute: that minute can't be decoded
    for s in 1 to 25 loop
      second('0');
    end loop;
    second('0', marker => '1');
    expect_invalid("after a partial first minute");

    send(T1);
    expect(T1, "a complete minute");

    send(T2);
    expect(T2, "the next minute");

    send(T3, bad_second => 30);
    expect_invalid("a minute with a receiver error (er) in second 30");

    send(T4, flip_bit => 22);
    expect_invalid("a minute with a minute parity error");

    send(T5, flip_bit => 52);
    expect_invalid("a minute with a date parity error");

    send(T6, skip_second => 40);
    expect_invalid("a minute with second 40 missing");

    send(T7);
    expect(T7, "every digit near its maximum");

    checks.summary("DCF decode unit testbench");
    done <= true;
    wait;
  end process stim_proc;

end architecture sim;
