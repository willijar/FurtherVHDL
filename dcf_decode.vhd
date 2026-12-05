-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : MSF Symbol detection
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose       : Example solution for decoding DCF data 
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity dcf_decode is
  generic(clk_freq : frequency);
  port (
    clk : in std_logic;                 -- clock
    rst : in std_logic;                 -- reset

    wr : in std_logic := '0';           -- write in
    mm : in std_logic := '0';           -- minute marker in
    ba : in std_logic := '0';           -- A bit in
    er : in std_logic := '0';           -- error in

    -- bcd representations of time components
    year   : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    month  : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    day    : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    hour   : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    minute : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    valid  : out std_logic                    := '0');

end;

architecture impl of dcf_decode is
  signal valid_i   : std_logic                                := '0';  -- internal  valid register
  signal err       : std_logic                                := '0';  -- checks if error inside minute
  signal bits      : std_logic_vector(0 to 60);  -- 60 bits received over minute
  signal bit_count : unsigned(n_bits(bits'length)-1 downto 0) := to_unsigned(1, 6);

  -- functio to reverse bits in a slv
  function rbits(a : std_logic_vector) return std_logic_vector is
    variable r : std_logic_vector(a'reverse_range);
  begin
    for i in a'range loop
      r(i) := a(i);
    end loop;
    return r;
  end rbits;
begin
  valid <= valid_i;
  --------------------------------------------------------------------------------
  -- decode process:: decode bits and output as valid if checksum is correct
  --------------------------------------------------------------------------------

end impl;
