-- SPDX-FileCopyrightText: 2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : msf_decode unit testbench
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams
-- Copyright : 2026 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose:
-- Self-checking unit testbench for msf_decode. msf_decode_testbench runs
-- msf_decode on the captured signal, which has no parity errors. This testbench
-- generates MSF minutes itself, so that it can also test bad ones, as msf_symbols
-- would deliver them:
--   - one wr pulse per second, with the A and B bits on ba and bb (and er if the
--     second was received badly);
--   - second 0 is the minute marker: wr with mm = '1';
--   - the bits sent during a minute give the time of the minute that starts at the
--     next marker.
-- After each marker it checks valid and the decoded time.
-- See https://en.wikipedia.org/wiki/Time_from_NPL_(MSF)
-- Run it with: task msf_decode_unit_testbench
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.util.all;

entity msf_decode_unit_testbench is
  generic (clk_freq : frequency := SIM_CLK_FREQ);  -- simulation clock frequency
end entity msf_decode_unit_testbench;

architecture sim of msf_decode_unit_testbench is
  shared variable checks : checker;     -- counts the checks and failures (see util.vhd)

  constant CLK_PERIOD : time := (1 sec) / (clk_freq / 1 Hz);

  -- a time and date as MSF sends it
  type msf_time is record
    year, month, day, weekday, hour, minute : natural;  -- weekday: 0 = Sunday ... 6 = Saturday
    summer                                  : boolean;  -- British Summer Time
  end record;

  subtype msf_bits is std_logic_vector(1 to 59);  -- the bits of seconds 1 to 59

  -- bcd_msb: n as a BCD number of the given number of bits, most significant bit first
  function bcd_msb(n : natural; bits : positive) return std_logic_vector is
    variable v : unsigned(7 downto 0) := to_unsigned((n / 10) * 16 + n mod 10, 8);
  begin
    return std_logic_vector(v(bits - 1 downto 0));
  end function;

  -- encode_a, encode_b: the A and B bits for a time. Bits 54 to 57 of B are odd parity
  -- over the year, the month and day, the day of the week, and the hour and minute.
  function encode_a(t : msf_time) return msf_bits is
    variable a : msf_bits := (others => '0');
  begin
    a(17 to 24) := bcd_msb(t.year mod 100, 8);
    a(25 to 29) := bcd_msb(t.month, 5);
    a(30 to 35) := bcd_msb(t.day, 6);
    a(36 to 38) := bcd_msb(t.weekday, 3);
    a(39 to 44) := bcd_msb(t.hour, 6);
    a(45 to 51) := bcd_msb(t.minute, 7);
    a(53 to 58) := "111111";                -- minute identifier
    return a;
  end function;

  function encode_b(a : msf_bits; summer : boolean) return msf_bits is
    variable b : msf_bits := (others => '0');
  begin
    b(54) := not (xor a(17 to 24));
    b(55) := not (xor a(25 to 35));
    b(56) := not (xor a(36 to 38));
    b(57) := not (xor a(39 to 51));
    b(58) := '1' when summer else '0';
    return b;
  end function;

  -- bcd: a number as two BCD digits, (1) tens and (0) units, as msf_decode outputs it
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

  function image(t : msf_time) return string is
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
  signal mm   : std_logic := '0';       -- minute marker (second 0)
  signal ba   : std_logic := '0';       -- the A bit for this second
  signal bb   : std_logic := '0';       -- the B bit for this second
  signal er   : std_logic := '0';       -- this second was received badly
  signal done : boolean   := false;

  signal year, month, day, hour, minute : bcd_digit_vector(1 downto 0);
  signal valid                          : std_logic;
begin

  uut : entity work.msf_decode
    generic map (clk_freq => clk_freq)
    port map (
      clk    => clk,
      rst    => rst,
      wr     => wr,
      mm     => mm,
      ba     => ba,
      bb     => bb,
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
      wait for CLK_PERIOD / 2;
      clk <= '1';
      wait for CLK_PERIOD / 2;
    end loop;
    wait;
  end process clk_proc;

  stim_proc : process
    -- one second: a wr pulse lasting one clock cycle, then a few idle cycles
    procedure second(a, b : std_logic; marker : std_logic := '0'; bad : std_logic := '0') is
    begin
      wait until rising_edge(clk);
      wr <= '1'; ba <= a; bb <= b; mm <= marker; er <= bad;
      wait until rising_edge(clk);
      wr <= '0'; ba <= '0'; bb <= '0'; mm <= '0'; er <= '0';
      for i in 1 to 8 loop
        wait until rising_edge(clk);
      end loop;
    end procedure;

    -- one minute after its marker: seconds 1 to 59 carrying t. Optionally
    -- mark one second as received badly, or flip one A or B bit without correcting its parity.
    procedure send(t : msf_time; bad_second, flip_a, flip_b : integer := -1) is
      variable a   : msf_bits := encode_a(t);
      variable b   : msf_bits := encode_b(a, t.summer);
      variable bad : std_logic;
    begin
      if flip_a >= 1 then
        a(flip_a) := not a(flip_a);
      end if;
      if flip_b >= 1 then
        b(flip_b) := not b(flip_b);
      end if;
      for s in a'range loop
        bad := '1' when s = bad_second else '0';
        second(a(s), b(s), bad => bad);
      end loop;
    end procedure;

    -- the minute marker (second 0): it ends the last minute sent and starts the next
    procedure marker is
    begin
      second('1', '1', marker => '1');
    end procedure;

    -- after a marker: valid should be '1' and the outputs t, or valid should be '0'
    procedure expect(t : msf_time; what : string) is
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

    constant T1 : msf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 19, minute => 51, summer => true);
    constant T2 : msf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 19, minute => 52, summer => true);
    constant T3 : msf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 19, minute => 53, summer => true);
    constant T4 : msf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 19, minute => 54, summer => true);
    constant T5 : msf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 19, minute => 55, summer => true);
    constant T6 : msf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 19, minute => 56, summer => true);
    constant T7 : msf_time := (year => 2015, month => 9, day => 30, weekday => 3, hour => 19, minute => 57, summer => true);
    constant T8 : msf_time := (year => 2026, month => 12, day => 31, weekday => 4, hour => 23, minute => 59, summer => false);
  begin
    rst <= '1';
    wait for 3 * CLK_PERIOD;
    wait until rising_edge(clk);
    rst <= '0';

    -- reception starts part-way through a minute: that minute can't be decoded
    for s in 1 to 25 loop
      second('0', '0');
    end loop;
    marker;
    expect_invalid("after a partial first minute");

    send(T1);
    marker;
    expect(T1, "a complete minute");

    send(T2);
    marker;
    expect(T2, "the next minute");

    send(T3, bad_second => 30);
    marker;
    expect_invalid("a minute with a receiver error (er) in second 30");

    send(T4);
    marker;
    expect(T4, "a good minute after one with a receiver error");

    send(T5, flip_a => 50);
    marker;
    expect_invalid("a minute with an hour and minute parity error (A bit 50 wrong)");

    send(T6, flip_b => 55);
    marker;
    expect_invalid("a minute with a month and day parity error (B bit 55 wrong)");

    send(T7, flip_a => 22);
    marker;
    expect_invalid("a minute with a year parity error (A bit 22 wrong)");

    send(T8);
    marker;
    expect(T8, "every digit near its maximum");

    checks.summary("MSF decode unit testbench");
    done <= true;
    wait;
  end process stim_proc;

end architecture sim;
