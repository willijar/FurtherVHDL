-- SPDX-FileCopyrightText: 2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : bist testbench
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams
--------------------------------------------------------------------------------
-- Purpose:
-- Self-checking testbench for bist, the built-in self-test of adder_cut.
-- It checks what the self-test does, not how:
--   - every non-zero 8-bit pattern is applied, and the test finishes;
--   - the fault-free adder passes, with the same signature every time;
--   - a reset in the middle of a test is handled;
--   - every fault that changes the adder's outputs makes the self-test fail,
--     and a fault that changes nothing lets it pass.
-- To know which faults are detectable, it applies all 256 inputs to a faulty
-- and a fault-free copy of the adder and compares them.
-- Run it with: task bist_testbench
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.util.all;

entity bist_testbench is
end entity bist_testbench;

architecture sim of bist_testbench is
  shared variable checks : checker;     -- counts the checks and failures (see util.vhd)

  constant CLK_PERIOD : time    := 10 ns;
  constant N_FAULTS   : natural := 56;   -- adder_cut: 28 nets, each stuck at 0 or at 1
  constant MAX_CYCLES : natural := 300;  -- a self-test must finish within this many cycles

  signal clk       : std_logic := '0';
  signal rst       : std_logic := '1';
  signal start     : std_logic := '0';
  signal tpg       : std_logic_vector(7 downto 0);
  signal response  : std_logic_vector(4 downto 0);
  signal signature : std_logic_vector(15 downto 0);
  signal done      : std_logic;
  signal pass      : std_logic;
  signal fault     : natural   := 0;    -- the fault injected into the adder under test
  signal stop      : boolean   := false;

  -- a fault-free and a faulty copy of the adder, to find which faults are detectable
  signal probe_in            : std_logic_vector(7 downto 0) := (others => '0');
  signal probe_fault         : natural                      := 0;
  signal probe_s0, probe_sf  : std_logic_vector(3 downto 0);
  signal probe_c0, probe_cf  : std_logic;

  function hex(v : std_logic_vector) return string is
  begin
    return to_hstring(v);
  end function;

  function describe(f : natural) return string is  -- e.g. "fault 23 (net 12 stuck at 0)"
  begin
    return "fault " & integer'image(f) & " (net " & integer'image((f + 1) / 2) & " stuck at "
      & integer'image(1 - f mod 2) & ")";
  end function;
begin

  cut : entity work.adder_cut
    port map (
      a     => tpg(7 downto 4),
      b     => tpg(3 downto 0),
      fault => fault,
      s     => response(3 downto 0),
      cout  => response(4));

  uut : entity work.bist
    port map (
      clk       => clk,
      rst       => rst,
      start     => start,
      tpg       => tpg,
      response  => response,
      signature => signature,
      done      => done,
      pass      => pass);

  probe_ok : entity work.adder_cut
    port map (a => probe_in(7 downto 4), b => probe_in(3 downto 0), fault => 0,
              s => probe_s0, cout => probe_c0);
  probe_bad : entity work.adder_cut
    port map (a => probe_in(7 downto 4), b => probe_in(3 downto 0), fault => probe_fault,
              s => probe_sf, cout => probe_cf);

  clk_proc : process
  begin
    while not stop loop
      clk <= '0';
      wait for CLK_PERIOD / 2;
      clk <= '1';
      wait for CLK_PERIOD / 2;
    end loop;
    wait;
  end process clk_proc;

  stim_proc : process
    type seen_array is array (0 to 255) of boolean;
    variable seen         : seen_array;
    variable cycles       : natural;
    variable n_seen       : natural;
    variable golden_sig   : std_logic_vector(15 downto 0);
    variable detectable   : boolean;
    variable n_detectable : natural := 0;
    variable n_detected   : natural := 0;

    -- one self-test with fault f: pulse start, record the patterns applied, and
    -- wait for done (or give up after MAX_CYCLES clock cycles)
    procedure self_test(f : natural) is
    begin
      fault  <= f;
      seen   := (others => false);
      cycles := 0;
      wait until rising_edge(clk);
      start <= '1';
      wait until rising_edge(clk);
      start <= '0';
      loop
        wait until rising_edge(clk);
        exit when done = '1';
        if not is_x(tpg) then
          seen(to_integer(unsigned(tpg))) := true;
        end if;
        cycles := cycles + 1;
        exit when cycles > MAX_CYCLES;
      end loop;
      wait for CLK_PERIOD / 4;          -- let pass and signature settle
    end procedure;

    impure function finished return boolean is
    begin
      return cycles <= MAX_CYCLES;
    end function;
  begin
    rst <= '1';
    wait for 3 * CLK_PERIOD;
    wait until rising_edge(clk);
    rst <= '0';

    -- the fault-free adder
    self_test(0);
    checks.check(finished, "no 'done' within " & integer'image(MAX_CYCLES)
                 & " clock cycles of 'start'");
    n_seen := 0;
    for v in 1 to 255 loop
      if seen(v) then
        n_seen := n_seen + 1;
      end if;
    end loop;
    checks.check(n_seen = 255, "the self-test applied " & integer'image(n_seen)
                 & " of the 255 non-zero patterns");
    checks.check(pass = '1', "the fault-free adder failed its self-test with signature x"""
                 & hex(signature) & """: if golden is not x""" & hex(signature) & """, set it to that;"
                 & " if it is, check the clock cycle in which pass compares the signature");
    golden_sig := signature;

    self_test(0);
    checks.check(signature = golden_sig, "a second fault-free test gave signature x"""
                 & hex(signature) & """, not x""" & hex(golden_sig) & """: is everything reset on 'start'?");

    -- a reset in the middle of a test
    wait until rising_edge(clk);
    start <= '1';
    wait until rising_edge(clk);
    start <= '0';
    for i in 1 to 100 loop
      wait until rising_edge(clk);
    end loop;
    rst <= '1';
    wait until rising_edge(clk);
    rst <= '0';
    self_test(0);
    checks.check(finished and pass = '1', "after a reset in the middle of a test, the next test "
                 & "did not pass (signature x""" & hex(signature) & """)");

    -- every single stuck-at fault
    for f in 1 to N_FAULTS loop
      probe_fault <= f;
      detectable  := false;
      for v in 0 to 255 loop
        probe_in <= std_logic_vector(to_unsigned(v, 8));
        wait for 1 ns;
        if probe_s0 /= probe_sf or probe_c0 /= probe_cf then
          detectable := true;
        end if;
      end loop;
      self_test(f);
      if detectable then
        n_detectable := n_detectable + 1;
        if not finished then
          checks.check(false, "the self-test with " & describe(f) & " didn't finish");
        else
          checks.check(pass = '0', describe(f) & " changes the adder's outputs, but "
                       & "its self-test passed (signature x""" & hex(signature) & """)");
        end if;
        if finished and pass = '0' then
          n_detected := n_detected + 1;
        end if;
      else
        checks.check(finished and pass = '1', describe(f) & " doesn't change any output, so its "
                     & "self-test should pass");
        report describe(f) & " can't change any output: it can't be detected" severity note;
      end if;
    end loop;
    report "Fault coverage: " & integer'image(n_detected) & " of " & integer'image(n_detectable)
      & " detectable faults detected (" & integer'image(N_FAULTS - n_detectable)
      & " of the " & integer'image(N_FAULTS) & " faults can't be detected)" severity note;

    checks.summary("BIST testbench");
    stop <= true;
    wait;
  end process stim_proc;

end architecture sim;
