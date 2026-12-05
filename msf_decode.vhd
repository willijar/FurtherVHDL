-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : MSF Symbol detection
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose       : Example solution for decoding MSF data 
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity msf_decode is
  generic(clk_freq : frequency);
  port (
    clk : in std_logic;                 -- clock
    rst : in std_logic;                 -- reset

    wr : in std_logic;                  -- write in
    mm : in std_logic;                  -- minute marker in
    ba : in std_logic;                  -- A bit in
    bb : in std_logic;                  -- B bit in
    er : in std_logic;                  -- error in

    -- bcd representations of time components
    year   : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    month  : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    day    : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    hour   : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    minute : out bcd_digit_vector(1 downto 0) := (others => (others => '0'));
    valid  : out std_logic                    := '0');
end;

architecture impl of msf_decode is
  signal valid_i        : std_logic                                  := '0';  -- internal  valid register
  signal err            : std_logic                                  := '0';  -- checks if error inside minute
  signal a_bits, b_bits : std_logic_vector(0 to 60);  -- 60 bits received over minute
  signal bit_count      : unsigned(n_bits(a_bits'length)-1 downto 0) := to_unsigned(1, 6);
begin
--------------------------------------------------------------------------------
-- Process should fill in vectors of the a and b bits received
-- and then on next minute marker
-- Use https://en.wikipedia.org/wiki/Time_from_NPL_(MSF)
-- to decode a_bits into bcd representations 
-- You can use the b bits to perform parity check.
-- In VHDL 2008 you can use xor over a std_logic_vector to do parity check
-- e.g. (xor(slv)='1') is odd parity check over slv vector
--------------------------------------------------------------------------------
  valid <= valid_i;

  --------------------------------------------------------------------------------
  -- decode process:: decode bits and output as valid if checksum is correct
  --------------------------------------------------------------------------------
  decode_proc : process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        valid_i <= '0';
        a_bits  <= (others => '0');
        b_bits  <= (others => '0');
        err     <= '1';
      elsif wr = '1' then
        bit_count                     <= bit_count + 1;
        a_bits(to_integer(bit_count)) <= ba;
        b_bits(to_integer(bit_count)) <= bb;
        if er = '1' then
          err <= '1';
        elsif mm = '1' then             -- start of new minute
          bit_count <= to_unsigned(1, bit_count'length);  -- next bit will be bit 1
          a_bits    <= (others => '0');
          b_bits    <= (others => '0');
          err       <= '0';             -- reset errors to 0
          if err = '0' then  -- no receiver errors in last minute so update time
            -- decode bcd digits - see https://en.wikipedia.org/wiki/Time_from_NPL_(MSF)
            year(0)   <= unsigned(a_bits(21 to 24));
            year(1)   <= unsigned(a_bits(17 to 20));
            month(0)  <= unsigned(a_bits(26 to 29));
            month(1)  <= unsigned("000" & a_bits(25 to 25));
            day(0)    <= unsigned(a_bits(32 to 35));
            day(1)    <= unsigned("00" & a_bits(30 to 31));
            hour(0)   <= unsigned(a_bits(41 to 44));
            hour(1)   <= unsigned("00" & a_bits(39 to 40));
            minute(0) <= unsigned(a_bits(48 to 51));
            minute(1) <= unsigned("0" & a_bits(45 to 47));

            -- check odd parity bits - 2008 VHDL has xor over a std_logic_vector
            if ((xor (a_bits(17 to 24) & b_bits(54)) = '1')            -- year
                and (xor (a_bits(25 to 35) & b_bits(55)) = '1')        -- day
                and (xor (a_bits(36 to 38) & b_bits(56)) = '1')        -- DOW
                and (xor (a_bits(39 to 51) & b_bits(57)) = '1')) then  -- time
              valid_i <= '1';  -- note this is set at end of minute for the next minute
            else
              valid_i <= '0';
            end if;
          else                          -- we had a receiver error
            valid_i <= '0';
          end if;
        end if;
      end if;
    end if;
  end process;
end impl;
