-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity rc_sample is
  generic(
    clk_freq   : frequency;
    max_jitter : time := 5 ms);         -- max jitter time (+/-)
  port (
    clk : in  std_logic;                -- clock
    rst : in  std_logic;                -- reset
    di  : in  std_logic;                -- data in
    tri : in  std_logic;                -- trigger in
    si  : in  std_logic;                -- second in
    do  : out byte;                     -- data out
    tro : out std_logic;                -- trigger out
    so  : out std_logic);               -- second out
end;

architecture impl of rc_sample is
  constant T_SAMPLE          : time     := 100 ms;  -- sample period
  constant SAMPLE_CYCLES     : positive := cycles(T_SAMPLE, clk_freq);    -- sample period in cycles
  constant MAX_JITTER_CYCLES : positive := cycles(max_jitter, clk_freq);  -- jitter in cycles

begin
--------------------------------------------------------------------------------
-- Recommend two processes
-- One to count how the number of many ones per sample period (restarting on tri='1')
-- Note the output is only one byte long however you will have probably
-- more than 256 samples per period. You should AVOID division on FPGA hardware
-- The second process will count the number of samples between tr pulses
-- and output so,tri and do provided we are within sample period +/- allowed jitter
--------------------------------------------------------------------------------

  do  <= BYTE_NULL;
  tro <= '0';
  so  <= '0';
end;
