-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : MSF Symbol detection
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose       : Template for Maximum lilelyhood symbol detection  for MSF signals
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity msf_symbols is
  generic(
    clk_freq      : frequency;          -- system clk frequency
    err_threshold : positive := 32);    -- max error distance allowed
  port (
    clk : in std_logic;                 -- clock
    rst : in std_logic;                 -- reset

    di  : in byte;                      -- data in
    tri : in std_logic;                 -- trigger in
    si  : in std_logic;                 -- second in

    wr  : out std_logic := '0';         -- write out
    lvl : out byte      := BYTE_NULL;   -- level out
    mmo : out std_logic := '0';         -- minute marker out
    bao : out std_logic := '0';         -- A bit out
    bbo : out std_logic := '0';         -- B bit out
    eo  : out std_logic := '0');        -- error out
end;

architecture impl of msf_symbols is

begin
--------------------------------------------------------------------------------
-- Options here depend on implementation choices made.
-- For recommended soft decision decoding at least  two processes.
-- one to update internal measure of probable symbol on very tr
-- and one to latch out the decision when we have made decision
-- combinational logic of tree of n-1 comparisons and multiplexers 
-- log2(n) deep can determine most probable signal
-- diff_sq function in util package can be used to determine distance squared
-- between bytes
--------------------------------------------------------------------------------

  wr  <= '0';                           -- write out
  lvl <= BYTE_NULL;                     -- level out
  mmo <= '0';                           -- minute marker out
  bao <= '0';                           -- A bit out
  bbo <= '0';                           -- B bit out
  eo  <= '0';                           -- error out
end;
