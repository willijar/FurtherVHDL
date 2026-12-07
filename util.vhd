-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : Utility library
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose       : Various bytes, BCD and hex functions - to VHDL 2008 standard
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.math_real.all;
use STD.textio.all;

package util is

  type frequency is range -2147483647 to 2147483647  -- (2^31)-1
    units
      Hz;
      kHz = 1000 Hz;
      MHz = 1000 kHz;
      GHz = 1000 MHz;
      THz = 1000 GHz;
    end units;

  -- config parameters
  constant SYS_CLK_FREQ : frequency := 100 MHz;   --100MHz for basys3
  constant SIM_CLK_FREQ : frequency := 25500 Hz;  -- lower simulation clk freq
  constant IP_DELAY     : time      := 50 ms;     -- input filter delay
  constant MAX_JITTER   : time      := 5 ms;  -- max acceptable jitter in sync pulses

  type period is record                 -- a time period
    start : time;
    stop  : time;
  end record;

  constant DROPOUT_PERIOD : period := (89889 ms, 94782 ms);  -- period during which signal will drop out
  constant NOISE_PERIOD   : period := (95 sec, 3600 sec);  -- period during which there will be noise

  subtype byte is unsigned(7 downto 0);
  type byte_vector is array (natural range <>) of byte;
  constant BYTE_NULL : byte := "00000000";
  constant BYTE_255  : byte := "11111111";

  subtype bcd_digit is unsigned(3 downto 0);
  type bcd_digit_vector is array (natural range <>) of bcd_digit;

  procedure hwrite(l     : inout line; value : in bcd_digit_vector);
  function n_bits(x      :       positive) return positive;
  function to_string(slv :       std_logic_vector) return string;
  subtype distance_sq is unsigned(2*byte'length-1 downto 0);
  function diff_sq(a, b  :       byte) return distance_sq;
  function mstime(t      :       time) return string;
  -- cycles: how many clock cycles of frequency f last for time t, rounded to the nearest
  function cycles(t      :       time; f : frequency) return natural;

  -- Pass/fail bookkeeping for the testbenches. Declare one with
  --   shared variable checks : checker;
  -- call checks.check(condition, "message") for each test, and
  -- checks.summary("name") at the end of the simulation.
  type checker is protected
    procedure check(ok : boolean; msg : string);  -- count a check; report msg if it fails
    procedure summary(name : string);             -- report the totals: PASS or FAIL
    impure function failures return natural;
  end protected checker;
end util;

package body util is

  -- return no bits (reg size) needed for x
  function n_bits(x : positive) return positive is
  begin
    return positive(ceil(log2(real(x))));
  end function;

  -- return a string form of a standard logic vector
  function to_string(slv : std_logic_vector) return string is
    variable l : line;
  begin
    for i in slv'range loop
      write(l, to_bit(slv(i)));
    end loop;
    return l.all;
  end function;

  -- write bcd digits out - overwrite hwrite function
  procedure hwrite(l : inout line; value : in bcd_digit_vector) is
  begin
    for i in value'range loop
      write(l, to_hstring(value(i)));
    end loop;
  end procedure;

  -- function determines square of difference between two bytes
  function diff_sq(a, b : byte)
    return distance_sq is
    variable d      : signed(a'length downto 0);
    variable result : signed(2*a'length+1 downto 0);
  begin
    d      := signed(std_logic_vector('0'&a))-signed(std_logic_vector('0'&b));
    result := d*d;
    return resize(unsigned(result), distance_sq'length);
  end function;

  -- function returns string of time in ms for printing
  function mstime(t : time) return string is
  begin
    return to_string(real(t / 1 ms), 3) & " ms";
  end;

  -- In real arithmetic: with integers, f / 1 kHz would truncate the 25.5 kHz simulation
  -- clock to 25 (a 2% error), and t * f would overflow 32 bits at 100 MHz.
  function cycles(t : time; f : frequency) return natural is
  begin
    return natural(real(t / 1 us) * real(f / 1 Hz) / 1.0e6);  -- natural(real) rounds
  end;

  type checker is protected body
    constant MAX_REPORTS : natural := 10;  -- report only the first few failures
    variable n_checks    : natural := 0;
    variable n_failed    : natural := 0;

    procedure check(ok : boolean; msg : string) is
    begin
      n_checks := n_checks + 1;
      if not ok then
        n_failed := n_failed + 1;
        if n_failed <= MAX_REPORTS then
          report msg severity error;
        elsif n_failed = MAX_REPORTS + 1 then
          report "further failures are not reported" severity error;
        end if;
      end if;
    end procedure;

    procedure summary(name : string) is
    begin
      if n_checks = 0 then
        report name & ": FAIL (nothing was checked: are the outputs changing?)" severity error;
      elsif n_failed = 0 then
        report name & ": PASS (" & integer'image(n_checks) & " checks)" severity note;
      else
        report name & ": FAIL (" & integer'image(n_failed) & " of " & integer'image(n_checks)
          & " checks failed)" severity error;
      end if;
    end procedure;

    impure function failures return natural is
    begin
      return n_failed;
    end function;
  end protected body checker;

end util;
