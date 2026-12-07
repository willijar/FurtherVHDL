-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : IO filter testbench
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- Test ip_filter entity, reading raw data from a file and adding noise or
-- signal drop out depending generic parameters, writing output to cap file
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.math_real.all;
use STD.textio.all;
use WORK.util.all;

entity ip_filter_testbench is
  generic (
    test_in_filename  : string    := "rc_data.cap";    -- input trace data
    test_out_filename : string    := "ip_filter.cap";  -- filename for output data
    clk_freq          : frequency := SIM_CLK_FREQ;  -- system clock frequency
    ip_delay          : time      := IP_DELAY;  --  how long to filter io for
    ip_pipe_len       : integer   := 4;      -- synchronisation pipe length
    seed              : integer   := 1;      -- seed for noise generation
    max_jitter        : time      := MAX_JITTER;    -- max acceptable jitter
    noise_threshold   : real      := 0.98);  -- if rand_real < this xxx_n=0 else =1 (noise)
end;

architecture impl of ip_filter_testbench is
  shared variable checks : checker;      -- counts the checks and failures
  constant CLK_PERIOD : time := (1 sec)/(clk_freq/1 Hz);

  signal eod : std_logic := '0';        -- End of data signal from trace reader
  signal clk : std_logic := '0';        -- system clock
  signal rst : std_logic := '1';        -- system reset

  signal dcf_r  : std_logic := '0';     -- raw dcf data from trace reader
  signal dcf_ri : std_logic := '0';     -- raw data in to dcf filter
  signal dcf_ro : std_logic := '0';  -- synchronised raw data out from dcf filter
  signal dcf_f  : std_logic := '0';     -- filtered data out from dcf filter

  signal msf_r  : std_logic := '0';     -- raw msf data from trace reader
  signal msf_ri : std_logic := '0';     -- raw data in to msf filter
  signal msf_ro : std_logic := '0';  -- synchronised raw data out from msf filter
  signal msf_f  : std_logic := '0';     -- filtered data out from msf filter

  signal dcf_n, msf_n : std_logic := '0';  -- noise masks

  signal max_jitter_stat : time := 0 ns;  -- used to record max jitter stat
begin

  dcf_ip_filter_uut : entity work.ip_filter
    generic map (
      ip_pipe_len => ip_pipe_len,
      clk_freq    => clk_freq,
      ip_delay    => ip_delay)
    port map (
      clk => clk,
      rst => rst,
      dri => dcf_ri,
      dro => dcf_ro,
      dfo => dcf_f);

  uut : entity work.ip_filter
    generic map (
      ip_pipe_len => ip_pipe_len,
      clk_freq    => clk_freq,
      ip_delay    => ip_delay)
    port map (
      clk => clk,
      rst => rst,
      dri => msf_ri,
      dro => msf_ro,
      dfo => msf_f);

--------------------------------------------------------------------------------
-- clkgen: generate clock signal until eod
--------------------------------------------------------------------------------
  clkgen : process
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
          string'("* IP Filter Testbench *") & LF &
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
    -- write out stats
    write(l, "Max jitter= "& mstime(max_jitter_stat));
    writeline(output, l);
    checks.summary("IP filter testbench");
    wait;
  end process;

  --------------------------------------------------------------------------------
  -- siggen: generate signals - adding in noise and dropout
  --------------------------------------------------------------------------------
  siggen : process(dcf_r, msf_r, dcf_n, msf_n)
  begin
    -- check for dropout period
    if (dropout_period.start < now) and (now < dropout_period.stop) then
      dcf_ri <= '0';
      msf_ri <= '0';
    else
      -- apply noise mask on signal
      dcf_ri <= dcf_r xor dcf_n;
      msf_ri <= msf_r xor msf_n;
    end if;
  end process;

--------------------------------------------------------------------------------
-- noisegen: generate noise signals
--------------------------------------------------------------------------------  
  noisegen : process
    variable seed1     : positive := seed + 1;  -- seed may be 0
    variable seed2     : positive := seed + 2;
    variable rand_real : real;
  -- variable dcf_n, msf_n : std_logic;     -- noise mask
  begin
    -- deterine noise mask
    uniform(seed1, seed2, rand_real);
    wait for (0.2+0.6*rand_real)*CLK_PERIOD;  -- offset noise from clk for illustrative purposes
    while eod = '0' loop
      wait for CLK_PERIOD;              -- determine noise per clk period.
      dcf_n <= '0';
      msf_n <= '0';
      -- check if inside noise period
      if (noise_period.start < now) and (now < noise_period.stop) then
        uniform(seed1, seed2, rand_real);
        if (rand_real >= noise_threshold) then
          dcf_n <= '1';
        end if;
        uniform(seed1, seed2, rand_real);
        if (rand_real >= noise_threshold) then
          msf_n <= '1';
        end if;
      end if;
    end loop;
    wait;
  end process;

  --------------------------------------------------------------------------------
  -- write_out: write out results to cap file which can be viewed with python
  -- plotcap script
  --------------------------------------------------------------------------------
  write_out : process
    file data_file     : text;
    variable data_line : line;
  begin
    file_open(data_file, test_out_filename, write_mode);
    write(data_line, string'("#dcf_ri dcf_ro dcf_f msf_ri msf_ro msf_f time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      wait on eod, dcf_ri, dcf_ro, dcf_f, msf_ri, msf_ro, msf_f;
      write(data_line, dcf_ri);
      write(data_line, ' ');
      write(data_line, dcf_ro);
      write(data_line, ' ');
      write(data_line, dcf_f);
      write(data_line, ' ');
      write(data_line, msf_ri);
      write(data_line, ' ');
      write(data_line, msf_ro);
      write(data_line, ' ');
      write(data_line, msf_f);
      write(data_line, ' ');
      write(data_line, now, unit => us);
      writeline(data_file, data_line);
    end loop;
    file_close(data_file);
    wait;
  end process;

--------------------------------------------------------------------------------
-- read_data: read data from cap file
--------------------------------------------------------------------------------
  read_data : process
    file data_file          : text;
    variable data_line      : line;
    variable dcf_rd, msf_rd : std_logic;
    variable t_var          : time;
  begin
    file_open(data_file, test_in_filename, read_mode);
    readline(data_file, data_line);     -- ignore header line
    while not endfile(data_file) loop
      readline(data_file, data_line);
      read(data_line, dcf_rd);          -- dcf_r
      read(data_line, msf_rd);          -- msf_r
      read(data_line, t_var);
      if t_var > now then
        wait for t_var - now;
      end if;
      dcf_r <= dcf_rd;
      msf_r <= msf_rd;
    end loop;
    file_close(data_file);
    eod <= '1';
    wait;
  end process;

--------------------------------------------------------------------------------
-- test_proc: Run self tests (using msf data)
-------------------------------------------------------------------------------- 
  test_proc : process(msf_r, msf_ri, msf_ro, msf_f)
    variable r_rise, r_fall, ri_rise, ri_fall : time;
    variable diff                             : time;
    variable diff_cycles                      : real;

    -- x to two decimal places, e.g. -0.10
    function fixed2(x : real) return string is
      constant N : integer := integer(x * 100.0);
      constant F : natural := abs(N) mod 100;
      constant DIGITS : string := integer'image(abs(N) / 100) & "." & integer'image(F / 10)
                                  & integer'image(F mod 10);
    begin
      if N < 0 then
        return "-" & DIGITS;
      end if;
      return DIGITS;
    end function;

  begin
    -- Check how long to rising and falling edge of output signals (up to noise generation when signal may change at clk freq)
    if now < noise_period.start then
      if rising_edge(msf_ro) then
        diff                                         := (now-ri_rise)-(ip_pipe_len-1)*CLK_PERIOD;
        diff_cycles                                  := real(diff /1 us)/real(CLK_PERIOD / 1 us);
        checks.check((diff_cycles >= 0.0) and (diff_cycles <= 1.0),
          "dro rising edge came " & fixed2(diff_cycles + real(ip_pipe_len - 1)) & " clock cycles after the"
          & " dri edge, expected between " & integer'image(ip_pipe_len - 1) & " and "
          & integer'image(ip_pipe_len) & " (ip_pipe_len = " & integer'image(ip_pipe_len) & ")");
      end if;
      if falling_edge(msf_ro) then
        diff                                         := (now-ri_fall)-(ip_pipe_len-1)*CLK_PERIOD;
        diff_cycles                                  := real(diff /1 us)/real(CLK_PERIOD / 1 us);
        checks.check((diff_cycles >= 0.0) and (diff_cycles <= 1.0),
          "dro falling edge came " & fixed2(diff_cycles + real(ip_pipe_len - 1)) & " clock cycles after the"
          & " dri edge, expected between " & integer'image(ip_pipe_len - 1) & " and "
          & integer'image(ip_pipe_len) & " (ip_pipe_len = " & integer'image(ip_pipe_len) & ")");
      end if;
    end if;

    -- check delay and jitter in filtered output
    if rising_edge(msf_f) then
      diff := abs((now-r_rise)-ip_delay);
      if diff > max_jitter_stat then
        max_jitter_stat <= diff;
      end if;
      checks.check((diff <= max_jitter),
        "filtered output not within expected tolerance, out by " & mstime(diff));
    elsif falling_edge(msf_f) then
      diff := abs((now-r_fall)-ip_delay);
      if diff > max_jitter_stat then
        max_jitter_stat <= diff;
      end if;
      checks.check((diff <= max_jitter),
        "filtered output not within expected tolerance, out by " & mstime(diff));
    end if;
    -- every clean pulse, and every clean gap, longer than ip_delay must reach the filtered
    -- output (so a filter whose output never changes fails), away from the drop-out and noise
    if now < noise_period.start
      and (now < dropout_period.start or now > dropout_period.stop + ip_delay + max_jitter) then
      if falling_edge(msf_r) and now - r_rise > ip_delay + max_jitter and r_rise > 0 ns then
        checks.check(msf_f = '1', "a " & mstime(now - r_rise) & " pulse ending at " & mstime(now)
                     & " never appeared on the filtered output");
      elsif rising_edge(msf_r) and now - r_fall > ip_delay + max_jitter and r_fall > 0 ns then
        checks.check(msf_f = '0', "a " & mstime(now - r_fall) & " gap ending at " & mstime(now)
                     & " never appeared on the filtered output");
      end if;
    end if;

    -- and record the rising and falling edge of driving signals
    if rising_edge(msf_r) then
      r_rise := now;
    elsif falling_edge(msf_r) then
      r_fall := now;
    end if;
    if rising_edge(msf_ri) then
      ri_rise := now;
    elsif falling_edge(msf_ri) then
      ri_fall := now;
    end if;
  end process;
end;

