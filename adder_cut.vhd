-- SPDX-FileCopyrightText: 2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : adder_cut: the circuit under test for the built-in self-test practical
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams
--------------------------------------------------------------------------------
-- Purpose:
-- A 4-bit ripple-carry adder, written gate by gate so that each of its 28 nets
-- can be made stuck at 0 or stuck at 1 (the single stuck-at fault model from the
-- Testing Digital Circuits video). This file is supplied: don't change it.
--
-- Nets: 1-4 are a(0)-a(3) and 5-8 are b(0)-b(3), as the adder sees them.
-- Full adder i (0 to 3) has nets 9+5i to 13+5i:
--   x = a xor b, sum = x xor carry-in, g = a and b, p = x and carry-in,
--   carry-out = g or p.
-- fault = 0 means no fault; fault = 2k-1 makes net k stuck at 0, and
-- fault = 2k makes it stuck at 1, so there are 56 faults (1 to 56).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity adder_cut is
  port (
    a     : in  std_logic_vector(3 downto 0);
    b     : in  std_logic_vector(3 downto 0);
    fault : in  natural := 0;           -- fault to inject: 0 for none
    s     : out std_logic_vector(3 downto 0);
    cout  : out std_logic);
end entity adder_cut;

architecture gates of adder_cut is
  -- inject: the value of net k, stuck at 0 or 1 if fault selects it
  function inject(v : std_logic; k : positive; f : natural) return std_logic is
  begin
    if f = 2*k - 1 then
      return '0';
    elsif f = 2*k then
      return '1';
    else
      return v;
    end if;
  end function;

  signal na, nb       : std_logic_vector(3 downto 0);  -- the inputs, as the adder sees them
  signal x, g, p, sum : std_logic_vector(3 downto 0);
  signal c            : std_logic_vector(4 downto 0);  -- carries; c(0) is the carry in
begin
  c(0) <= '0';                          -- no carry in

  full_adders : for i in 0 to 3 generate
    na(i)    <= inject(a(i), 1 + i, fault);
    nb(i)    <= inject(b(i), 5 + i, fault);
    x(i)     <= inject(na(i) xor nb(i), 9 + 5*i, fault);
    sum(i)   <= inject(x(i) xor c(i), 10 + 5*i, fault);
    g(i)     <= inject(na(i) and nb(i), 11 + 5*i, fault);
    p(i)     <= inject(x(i) and c(i), 12 + 5*i, fault);
    c(i + 1) <= inject(g(i) or p(i), 13 + 5*i, fault);
  end generate;

  s    <= sum;
  cout <= c(4);
end architecture gates;
