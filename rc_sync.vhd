-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
-------------------------------------------------------------------------------
-- This entity/arthcitectur pair generates a trigger out (every 100ms) and
-- seconds output pulse from filtered data provided 
-- these must be synchronized with unfiltered data i.e. must account for ip_delay on the filtered data
-------------------------------------------------------------------------------
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity rc_sync is
  generic (
    clk_freq            : frequency;    -- system clock frequency.
    max_unsync_duration : time := 2 sec;  -- max time without successful triggers before unsynced/resynced
    ip_delay            : time := IP_DELAY);  -- delay in input signal due to filtering
  port (
    clk : in  std_logic;                -- system clock
    rst : in  std_logic;                -- reset
    dfi : in  std_logic;                -- data filtered in
    tr  : out std_logic;                -- trigger out
    so  : out std_logic);               -- second out
end;

architecture impl of rc_sync is
  -- define constants: cycles(t, clk_freq) in util.vhd converts a time to a number of clock cycles
  -- determine max count required and define suitable counter type
  constant max_unsync_cycles : positive := cycles(max_unsync_duration, clk_freq);  -- max unsync clk pulses
  subtype counter is unsigned(n_bits(max_unsync_cycles)-1 downto 0);
  constant tr_cycles         : positive := (clk_freq/ tr_freq);  -- how many clock pulses per tr
  constant n_sync_cycles     : positive := ??;  -- sync period in cycles
  -- ...

  -- define counter registers and local signals here
  signal unsync_count : counter := (others => '0');  -- counts down clock cycles between successful second detection
  -- ...

begin
--------------------------------------------------------------------------------
-- Recommend three processes
-- One to count how long you have been unsynchronised. If this longer than max_unsync_duration
-- tr and so sync outputs should be zero.
-- Second to count the zeros before a sync pulse
-- Third to generate the tr and so signals.
-- Remember that the input dfi signal has been delayed by ip_delay so
-- so the output pulses should take account of this so they are synchronised with the
-- undelayed raw data
--------------------------------------------------------------------------------

  tr <= '0';
  so <= '0';
end;

