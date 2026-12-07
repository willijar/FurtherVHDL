-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : ip_filter entity/architecture pair
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams
-- Copyright : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose:
-- Implement a shift register input buffer to eliminate metastability
-- and signal averaging to remove noise from the input binary stream
--------------------------------------------------------------------------------
library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity ip_filter is
  generic (
    clk_freq    : frequency;            -- system clk frequency
    ip_pipe_len : positive := 2;        -- length of synchronisation buffer 
    ip_delay    : time     := 50 ms);   -- averaging time for noise filtering
  port (
    clk : in  std_logic;                -- master system clock
    rst : in  std_logic;                -- synchronous reset
    dri : in  std_logic;                -- raw data in
    dro : out std_logic;                -- buffered raw data out
    dfo : out std_logic := '0');        -- filtered data out
end;

architecture impl of ip_filter is
  constant IP_DELAY_CYCLES : positive := cycles(ip_delay, clk_freq);  -- ip_delay in clock cycles (see util.vhd)
-- Use ASYNC_REG on all flip-flops that form the metastability reduction chain to 
-- ensure they are grouped in the same SLICE/CLB for the shortest possible routing delay. 
-- e.g. if your synchronising chain is called shift_reg
-- attribute ASYNC_REG              : string;
-- attribute ASYNC_REG of shift_reg : signal is "TRUE";
begin
--------------------------------------------------------------------------------
-- Recommend two processes
-- One to implement the synchronisation shift register buffer 
-- and another to implement the simple filtering by counting 0s and 1s
-- VHDL-2008 lets you read an output port, but this course keeps the _i convention:
-- if you need to read dro, create an internal signal dro_i, read that, and connect
-- the output dro to it
--------------------------------------------------------------------------------

  dro <= '0';
  dfo <= '0';
end impl;
