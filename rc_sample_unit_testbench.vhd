-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : rc_sample unit testbench (your own testbench)
-- Project   : FurtherVHDL practical
-- Author    : your name
--------------------------------------------------------------------------------
-- Purpose:
-- A self-checking testbench for rc_sample that you complete yourself. Unlike
-- rc_sample_testbench, it does not read a trace file: it generates its own
-- tri pulses and di patterns, so you know exactly what each sample value
-- should be. See the Advanced Testbenches video and the rc_sample chapter of
-- the workbook. Run it with: task rc_sample_unit_testbench
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.util.all;

entity rc_sample_unit_testbench is
  generic (clk_freq : frequency := SIM_CLK_FREQ);  -- simulation clock frequency
end entity rc_sample_unit_testbench;

architecture sim of rc_sample_unit_testbench is
  shared variable checks : checker;     -- counts the checks and failures (see util.vhd)

  constant clk_period : time := (1 sec) / (clk_freq / 1 Hz);
  constant t_sample   : time := 100 ms;  -- one sampling slot

  signal clk  : std_logic := '0';
  signal rst  : std_logic := '0';
  signal di   : std_logic := '0';       -- data in
  signal tri  : std_logic := '0';       -- trigger in: start of a slot
  signal si   : std_logic := '0';       -- second in
  signal do   : byte;                   -- sample value out
  signal tro  : std_logic;              -- trigger out
  signal so   : std_logic;              -- second out
  signal done : boolean   := false;     -- set when the tests have finished
begin

  uut : entity work.rc_sample
    generic map (clk_freq => clk_freq)
    port map (
      clk => clk,
      rst => rst,
      di  => di,
      tri => tri,
      si  => si,
      do  => do,
      tro => tro,
      so  => so);

  clk_proc : process                    -- clock until the tests are done
  begin
    while not done loop
      clk <= '0';
      wait for clk_period / 2;
      clk <= '1';
      wait for clk_period / 2;
    end loop;
    wait;
  end process clk_proc;

  stim_proc : process
    -- TODO: write a procedure that runs one 100 ms slot. It should pulse tri for
    -- one clock cycle, then hold di high for a given fraction of the slot and low
    -- for the rest.

    -- TODO: check each sample value when tro shows it is ready, against the value
    -- you expect for that slot. Use checks.check(condition, "message"), and allow a
    -- small tolerance: how exact can a scaled count be?
  begin
    rst <= '1';
    wait for 3 * clk_period;
    wait until rising_edge(clk);
    rst <= '0';

    -- TODO: your tests. For example, slots with di high for 0%, 25%, 50%, 75% and
    -- 100% of the time. What else could go wrong: a slot that is too short or too
    -- long, or a reset in the middle of a slot?

    checks.summary("RC sample unit testbench");
    done <= true;
    wait;
  end process stim_proc;

end architecture sim;
