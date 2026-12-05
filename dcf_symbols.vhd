-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : MSF Symbol detection
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose       : Example solution for maximum lilelyhood symbol detection
--                 for DCF signals
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity dcf_symbols is
  generic(
    clk_freq      : frequency;          -- system clk frequency
    max_jitter    : time    := 5 ms;    -- max jitter time (+/-)
    err_threshold : integer := 32);     -- max error distance allowed

  port (
    clk : in std_logic;                 -- clock
    rst : in std_logic;                 -- reset

    di  : in byte;                      -- data in
    tri : in std_logic;                 -- trigger in
    si  : in std_logic;                 -- second in

    wr  : out std_logic := '0';         -- write out
    lvl : out byte      := byte_null;   -- level out
    mgo : out std_logic := '0';         -- minute gap out
    bo  : out std_logic := '0';         --  bit out
    eo  : out std_logic := '0');        -- error out
end;

architecture euclidian of dcf_symbols is

begin

  wr  <= '0';
  lvl <= byte_null;
  mgo <= '0';
  bo  <= '0';
  eo  <= '1';

end;
