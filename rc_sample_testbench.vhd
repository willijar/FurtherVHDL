-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : rc_sample testbench
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- Test rc_sample entity, reading captured data from rc_sync
--------------------------------------------------------------------------------
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use STD.textio.all;
use WORK.util.all;

entity rc_sample_testbench is
  generic (
    test_in_filename  : string    := "rc_sync.cap";    -- input test data
    test_out_filename : string    := "rc_sample.cap";  -- filename for output data
    clk_freq          : frequency := SIM_CLK_FREQ;  -- system clock frequency
    max_jitter        : time      := 5 ms;  -- max jitter to be accepted by sampler
    seed              : integer   := 1);    -- random seed
end;

architecture impl of rc_sample_testbench is
  shared variable checks : checker;      -- counts the checks and failures

  constant T_SAMPLE : time := 100 ms;

  signal eod : std_logic := '0';
  signal clk : std_logic := '0';
  signal rst : std_logic := '0';

  signal dcf_di  : std_logic := '0';              -- raw data in from ip_filter
  signal dcf_tri : std_logic := '0';              -- trigger in from rc_sync
  signal dcf_si  : std_logic := '0';              -- second in from rc_sync
  signal dcf_do  : byte      := (others => 'X');  -- sample (byte) data out 
  signal dcf_tro : std_logic := 'X';              -- trigger out
  signal dcf_so  : std_logic := 'X';              -- second out

  signal msf_di  : std_logic := '0';              -- raw data in from ip_filter
  signal msf_tri : std_logic := '0';              -- trigger in from rc_sync
  signal msf_si  : std_logic := '0';              -- second in from rc_sync
  signal msf_do  : byte      := (others => 'X');  -- sample (byte) data out 
  signal msf_tro : std_logic := 'X';              -- trigger out
  signal msf_so  : std_logic := 'X';              -- second out

begin

  dcf_rc_sample_uut : entity WORK.rc_sample
    generic map (
      clk_freq   => clk_freq,
      max_jitter => max_jitter)
    port map (
      clk => clk,
      rst => rst,
      di  => dcf_di,
      tri => dcf_tri,
      si  => dcf_si,
      do  => dcf_do,
      tro => dcf_tro,
      so  => dcf_so);

  uut : entity WORK.rc_sample
    generic map (
      clk_freq   => clk_freq,
      max_jitter => max_jitter)
    port map (
      clk => clk,
      rst => rst,
      di  => msf_di,
      tri => msf_tri,
      si  => msf_si,
      do  => msf_do,
      tro => msf_tro,
      so  => msf_so);

--------------------------------------------------------------------------------
-- clkgen: generate clock signal until eod
--------------------------------------------------------------------------------
  clkgen : process
    constant CLK_PERIOD : time := (1 sec)/(clk_freq/1 Hz);
  begin
    while eod = '0' loop
      clk <= '0';
      wait for CLK_PERIOD/2;
      clk <= '1';
      wait for CLK_PERIOD/2;
    end loop;
    wait;
  end process;

--------------------------------------------------------------------------------
-- rstgen: generate reset signal
--------------------------------------------------------------------------------
  rstgen : process
  begin
    rst <= '1';
    wait for 150 ms;
    wait until rising_edge(clk);        -- disassert synchronously
    rst <= '0';
    wait;
  end process;

--------------------------------------------------------------------------------
-- progress_report: print out progress to terminal
--------------------------------------------------------------------------------
  progress_report : process
    variable t : time := now;
    variable l : line;
  begin
    write(l, LF & string'("* * * * * * * * * * * * *") & LF &
          string'("* RC sample Testbench  *") & LF &
          string'("* * * * * * * * * * * * *"));
    writeline(output, l);
    while eod = '0' loop
      wait until rising_edge(clk);
      if (now - t >= 10 sec) then
        write(l, string'("--- "));
        write(l, integer(now / 1 sec), right, 3);
        write(l, string'(" sec ---"));
        writeline(output, l);
        t := t + 10 sec;
      end if;
    end loop;
    checks.summary("RC sample testbench");
    wait;
  end process;

--------------------------------------------------------------------------------
-- read_data: read test data from file
--------------------------------------------------------------------------------
  read_data : process
    file data_file       : text;
    variable data_line   : line;
    variable dcf_di_var  : std_logic;
    variable dcf_tri_var : std_logic;
    variable dcf_si_var  : std_logic;
    variable msf_di_var  : std_logic;
    variable msf_tri_var : std_logic;
    variable msf_si_var  : std_logic;
    variable t_var       : time;
  begin
    file_open(data_file, test_in_filename, read_mode);
    readline(data_file, data_line);     -- ignore header line
    while not endfile(data_file) loop
      readline(data_file, data_line);
      read(data_line, dcf_di_var);
      read(data_line, dcf_tri_var);
      read(data_line, dcf_si_var);
      read(data_line, msf_di_var);
      read(data_line, msf_tri_var);
      read(data_line, msf_si_var);
      read(data_line, t_var);
      if t_var > now then
        wait for t_var - now;
      end if;
      dcf_di  <= dcf_di_var;
      dcf_tri <= dcf_tri_var;
      dcf_si  <= dcf_si_var;
      msf_di  <= msf_di_var;
      msf_tri <= msf_tri_var;
      msf_si  <= msf_si_var;
    end loop;
    file_close(data_file);
    eod <= '1';
    wait;
  end process;



--------------------------------------------------------------------------------
-- write_out: write out results to a cap file
--------------------------------------------------------------------------------
  write_out : process
    file data_file     : text;
    variable data_line : line;
  begin
    file_open(data_file, test_out_filename, write_mode);
    write(data_line, string'("#dcf_do dcf_so dcf_tro msf_do msf_so msf_tro time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      wait on eod, dcf_so, dcf_tro, msf_do, msf_so, msf_tro;
      hwrite(data_line, dcf_do);
      write(data_line, ' ');
      write(data_line, dcf_so);
      write(data_line, ' ');
      write(data_line, dcf_tro);
      write(data_line, ' ');
      hwrite(data_line, msf_do);
      write(data_line, ' ');
      write(data_line, msf_so);
      write(data_line, ' ');
      write(data_line, msf_tro);
      write(data_line, ' ');
      write(data_line, now, unit => us);
      writeline(data_file, data_line);
    end loop;
    file_close(data_file);
    wait;
  end process;

--------------------------------------------------------------------------------
-- msf_test_proc: self tests on the msf outputs
--   - do is 0 during reset
--   - so is only high together with tro, and tro is one clock cycle long
--   - while the signal is clean (before NOISE_PERIOD), each sample value is
--     close to the fraction of the last slot that di was high, scaled to 0..255
--   - while the signal is clean, every whole 100 ms slot gives an output on tro
--------------------------------------------------------------------------------
  msf_test_proc : process(clk)
    constant SLOT_CYCLES : natural := (T_SAMPLE / 1 ms) * (clk_freq / 1 Hz) / 1000;  -- cycles per 100 ms
    constant TOLERANCE   : natural := 16;     -- allowed difference in the 0..255 sample value
    variable high_cycles : natural := 0;      -- cycles that di was high in this slot
    variable slot_count : natural := 0;      -- cycles since the last tri
    variable expected    : integer := -1;     -- expected value for the last slot (-1: none)
    variable tro_last    : std_logic := '0';
    variable reset_seen  : boolean   := false;  -- the reset check has been made
    variable n_slots     : natural   := 0;      -- whole slots while the signal is clean
    variable n_outputs   : natural   := 0;      -- tro pulses while the signal is clean
    variable counted     : boolean   := false;  -- the output count has been checked
  begin
    if rising_edge(clk) then
      if rst = '1' then
        if not reset_seen then
          checks.check(msf_do = 0, "'msf_do' not 0 during reset");
          reset_seen := true;
        end if;
        high_cycles := 0;
        slot_count := 0;
        expected    := -1;
      else
        if msf_tri = '1' then             -- end of a slot: work out what it should give
          if slot_count > SLOT_CYCLES * 9 / 10 and slot_count < SLOT_CYCLES * 11 / 10 then
            expected := integer(255.0 * real(high_cycles) / real(slot_count));
            if now < NOISE_PERIOD.start then
              n_slots := n_slots + 1;
            end if;
          else
            expected := -1;                 -- not a whole slot: don't check it
          end if;
          high_cycles := 0;
          slot_count := 0;
        else
          slot_count := slot_count + 1;
          if msf_di = '1' then
            high_cycles := high_cycles + 1;
          end if;
        end if;
        if msf_so = '1' then
          checks.check(msf_tro = '1', "'msf_so' high without 'msf_tro'");
        end if;
        if msf_tro = '1' then
          if now < NOISE_PERIOD.start and tro_last = '0' then
            n_outputs := n_outputs + 1;
          end if;
          checks.check(tro_last = '0', "'msf_tro' longer than one clock cycle");
          if expected >= 0 and now < NOISE_PERIOD.start then
            checks.check(abs(to_integer(msf_do) - expected) <= TOLERANCE,
              "sample value " & integer'image(to_integer(msf_do)) & " but the input was high for "
              & integer'image(expected * 100 / 255) & "% of the slot (expected about "
              & integer'image(expected) & ") at " & mstime(now));
          end if;
        end if;
        tro_last := msf_tro;
        if now >= NOISE_PERIOD.start and not counted then  -- the clean part has ended
          checks.check(n_slots > 0 and n_outputs + 2 >= n_slots, integer'image(n_outputs)
                       & " outputs on 'msf_tro' for " & integer'image(n_slots)
                       & " whole 100 ms slots while the signal was clean");
          counted := true;
        end if;
      end if;
    end if;
  end process msf_test_proc;

--------------------------------------------------------------------------------
-- slot_test_proc: each output on 'msf_tro' belongs to the slot that the last 'msf_tri'
-- ended, so
--   - 'msf_so' must equal the 'msf_si' that came with that 'msf_tri'
--   - a slot shorter or longer than 100 ms +/- max_jitter must give no output
--     (slots within two clock cycles of either limit are not judged)
--------------------------------------------------------------------------------
  slot_test_proc : process(clk)
    constant SLOT_CYCLES   : natural := (T_SAMPLE / 1 ms) * (clk_freq / 1 Hz) / 1000;  -- cycles per 100 ms
    constant JITTER_CYCLES : natural := (max_jitter / 1 us) * (clk_freq / 1 Hz) / 1000000;
    variable slot_count    : natural   := 0;      -- cycles since the last tri
    variable slot_len      : natural   := 0;      -- length of the slot the last tri ended
    variable outside       : boolean   := false;  -- that slot is outside the limits
    variable si_at_tri     : std_logic := '0';    -- si that came with the last tri
    variable output_seen   : boolean   := false;  -- an output has been given for that slot
    variable started       : boolean   := false;  -- a tri has been seen since reset
    variable tro_last      : std_logic := '0';
  begin
    if rising_edge(clk) then
      if rst = '1' then
        slot_count := 0;
        started    := false;
      else
        if msf_tro = '1' and tro_last = '0' and started and not output_seen then
          output_seen := true;
          checks.check(msf_so = si_at_tri, "'msf_so' is " & std_logic'image(msf_so) & " but 'msf_si' was "
                       & std_logic'image(si_at_tri) & " for its slot, at " & mstime(now)
                       & ": 'so' must mark the slot that starts a second");
          checks.check(not outside, "an output for a slot of " & integer'image(slot_len * 100 / SLOT_CYCLES)
                       & " ms ending at about " & mstime(now) & ": only slots of 100 ms +/- max_jitter"
                       & " should give an output");
        end if;
        if msf_tri = '1' then
          slot_len    := slot_count;
          outside     := slot_len + 2 < SLOT_CYCLES - JITTER_CYCLES or slot_len > SLOT_CYCLES + JITTER_CYCLES + 2;
          si_at_tri   := msf_si;
          output_seen := false;
          started     := true;
          slot_count  := 0;
        else
          slot_count := slot_count + 1;
        end if;
        tro_last := msf_tro;
      end if;
    end if;
  end process slot_test_proc;

end;
