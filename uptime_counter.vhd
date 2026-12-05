-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : uptime counter entity/architecture pair
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams after Marc Eberhard
--------------------------------------------------------------------------------
-- Purpose:
-- Test design example for demonstration writing self-checking
-- testbenches
--------------------------------------------------------------------------------
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity uptime_counter is
  generic (
    gate_delay : time     := 1 ns;
    width      : positive := 64);
  port (
    clk : in  std_logic;                -- master system clock
    rst : in  std_logic;                -- synchronous reset
    -- counter out
    cnt : out std_logic_vector((width-1) downto 0) := (others => '0'));
end uptime_counter;

architecture rtl of uptime_counter is
  signal cnt_int : unsigned((width-1) downto 0) := (others => '0');
begin
  cnt <= std_logic_vector(cnt_int);
  process
  begin
    wait until rising_edge(clk);
    if (rst = '1') then
      cnt_int <= (others => '0') after gate_delay;
    else
      cnt_int <= cnt_int+1 after gate_delay;
    end if;
  end process;
end rtl;

