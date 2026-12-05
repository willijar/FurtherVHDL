-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : 7 Segment Display Driver Solution
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2019 Dr. J.A.R. Williams, Aston University
--------------------------------------------------------------------------------
-- Purpose       : Drive 4 digit 7 segment display from BCD input
--               : including decimal point.
--------------------------------------------------------------------------------
-- Revisions     :
-- Date       Version      Author           Description
-- 2016-06-01   1.0   John A.R. Williams    Created
-- 2019-04-02   2.0   John A.R. Williams    Use clk and clk_en
--------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity display is
  port (
    clk: in STD_LOGIC;
    clk_en: in  STD_LOGIC; -- refresh clock enable should be <=1kHz
    bcd: in STD_LOGIC_VECTOR(15 downto 0):=(others=>'0'); -- 4 BCD digits
    dp_on: in STD_LOGIC_VECTOR(3 downto 0):="0000" ; -- dp on enable
    -- Outputs to connect directly to external display hardware
    segments : out STD_LOGIC_VECTOR (6 downto 0); -- 7 segments cathode drive
    dp: out STD_LOGIC; -- decimal point 
    anodes   : out STD_LOGIC_VECTOR (3 downto 0) -- anode drive (0 is on)
    );
end display;

architecture behavioral of display is
  signal digit : STD_LOGIC_VECTOR(3 downto 0);
  signal anodes_i : STD_LOGIC_VECTOR (3 downto 0) := "1110";
  
begin

  -- lookup table mapping digits to segments
  segment_proc: process(digit)
  begin
    case digit is   -- Cathodes   GFEDCBA
      when "0000" => segments <= "1000000";    
      when "0001" => segments <= "1111001";
      when "0010" => segments <= "0100100";
      when "0011" => segments <= "0110000";
      when "0100" => segments <= "0011001";
      when "0101" => segments <= "0010010";
      when "0110" => segments <= "0000010";
      when "0111" => segments <= "1111000";
      when "1000" => segments <= "0000000";
      when "1001" => segments <= "0010000";
      --when "1010" => segments <= "0001001"; -- X
      --when "1011" => segments <= "1000011";
      --when "1100" => segments <= "1100001";
      when others => segments <= "1111111"; -- all off if >12
    end case;
  end process;

  -- multiplexing process scan across anodes and digits
  mux_proc: process(clk)
  begin
    if rising_edge(clk) then
      if clk_en = '1' then              -- clock enable, not a gated clock
        anodes   <= anodes_i;
        anodes_i <= anodes_i(2 downto 0) & anodes_i(3);  -- rotate to the next digit
        if anodes_i(0) = '0' then
          digit <= bcd(3 downto 0);
          dp    <= not dp_on(0);
        elsif anodes_i(1) = '0' then
          digit <= bcd(7 downto 4);
          dp    <= not dp_on(1);
        elsif anodes_i(2) = '0' then
          digit <= bcd(11 downto 8);
          dp    <= not dp_on(2);
        elsif anodes_i(3) = '0' then
          digit <= bcd(15 downto 12);
          dp    <= not dp_on(3);
        else                            -- illegal state (no anode on): recover
          anodes_i <= "1110";           -- overrides the rotate above
          digit    <= "1000";
        end if;
      end if;
    end if;
  end process;
  
end behavioral;
