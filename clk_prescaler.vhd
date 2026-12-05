-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Template to implement a clock prescaler
-- Copyright 2017-2023 Aston University

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use ieee.math_real.all;

entity clk_prescaler is
  generic (
    n: integer                   --  divide clk by n to generate clk_div
  );
  port (
    clk: in std_logic;           -- input (system) clock
    clk_div: out std_logic:='0'  -- output clock enable signal at freq=clk/n
    );
end clk_prescaler;

architecture rtl of clk_prescaler is
  -- determine required register bit length pre-synthesis as constant
  constant no_bits: integer:=integer(ceil(log2(real(n))));
  -- counting up is more efficient than counting down in Vivado synthesis
  signal count: unsigned(no_bits-1 downto 0) :=(others=>'0');
begin
  
  -- Clocked synchronous process sets clk_div to 1 for a single period
  -- every n clk pulses.
  cp: process(clk)
  begin
    if(rising_edge(clk)) then
      if (count=to_unsigned(n-1,no_bits)) then
        clk_div<='1';
        count<=(others=>'0');
      else
        clk_div<='0';
        count<=count+1;
      end if;
    end if;
  end process;

end rtl;
