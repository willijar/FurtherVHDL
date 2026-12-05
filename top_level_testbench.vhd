-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : IO filter testbench
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- Testbench used to produce graphs showing overall operation and 
-- timing of signals
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.math_real.all;
use STD.textio.all;
use WORK.util.all;

entity top_level_testbench is
  generic (
    test_in_filename  : string    := "trace_reader.dat";  -- input trace data
    test_out_filename : string    := "top_level.cap";  -- filename for output data
    clk_freq          : frequency := SIM_CLK_FREQ;  -- system clock frequency
    ip_delay          : time      := IP_DELAY;  --  how long to filter io for 
    seed              : integer   := 1;     -- seed for noise generation
    noise_threshold   : real      := 0.98;  -- if rand_real < this xxx_n=0 else =1 (noise)
    noise_timescale   : time      := 1 ms);  -- maximum duration of noise "spike"
end;

architecture impl of top_level_testbench is
  shared variable checks : checker;      -- counts the checks and failures

  -- What was broadcast: the capture was recorded on 30 September 2015. The
  -- first complete minute gives 19:50 at about FIRST_TIME, then one minute later
  -- for each 60 s of the capture.
  constant FIRST_TIME : time := 85 sec;
  constant clk_period : time := (1 sec)/(clk_freq/1 Hz);

  signal eod : std_logic := '0';

  signal clk          : std_logic := '0';
  signal rst, btn_rst : std_logic := '0';

  signal msf_n, msf_r, msf_ri, msf_ro, msf_f : std_logic := '0';
  signal dcf_n, dcf_r, dcf_ri, dcf_ro, dcf_f : std_logic := '0';
  -- sync signals
  signal tr_sync, sec_sync                   : std_logic;
  -- sample signals
  signal data_sample                         : byte;
  signal tr_samp, sec_samp                   : std_logic;
  -- msf symbol signals
  signal lvl                                 : byte;
  signal wr                                  : std_logic;
  signal mm, ba, bb, er                      : std_logic;
-- msf decode signals 
  signal valid                               : std_logic;
  signal year, month, day, hour, minute      : bcd_digit_vector(1 downto 0);
begin

  trace_reader_unit : entity work.trace_reader
    generic map (trace_filename => test_in_filename)
    port map (
      eod   => eod,
      dcf_r => dcf_r,
      msf_r => msf_r);

  -- Reset Logic
  reset_logic_unit : entity WORK.reset_logic
    port map (clk => clk, en => btn_rst, rst => rst);

-- rc units in turn
  ip_filter_unit : entity work.ip_filter
    generic map (
      clk_freq    => CLK_FREQ,
      ip_pipe_len => 2,
      ip_delay    => IP_DELAY)
    port map (
      clk => clk,
      rst => rst,
      dri => msf_ri,
      dro => msf_ro,
      dfo => msf_f);

  sync_unit : entity work.rc_sync
    generic map (
      clk_freq => CLK_FREQ,
      ip_delay => IP_DELAY)
    port map (
      clk => clk,
      rst => rst,
      dfi => msf_f,
      tr  => tr_sync,
      so  => sec_sync);

  sample_unit : entity work.rc_sample
    generic map (clk_freq => CLK_FREQ)
    port map(
      clk => clk,
      rst => rst,
      di  => msf_ro,
      tri => tr_sync,
      si  => sec_sync,
      do  => data_sample,
      tro => tr_samp,
      so  => sec_samp);

  symbol_unit : entity work.msf_symbols
    generic map (clk_freq => CLK_FREQ)
    port map (
      clk => clk,
      rst => rst,
      di  => data_sample,
      tri => tr_samp,
      si  => sec_samp,
      wr  => wr,
      lvl => lvl,
      mmo => mm,
      bao => ba,
      bbo => bb,
      eo  => er);

  uut : entity work.msf_decode
    generic map (clk_freq => CLK_FREQ)
    port map (
      clk    => clk,
      rst    => rst,
      -- ip
      wr     => wr,
      mm     => mm,
      ba     => ba,
      bb     => bb,
      er     => er,
      -- op
      year   => year,
      month  => month,
      day    => day,
      hour   => hour,
      minute => minute,
      valid  => valid);

--------------------------------------------------------------------------------
-- clkgen: generate clock signal until eod
--------------------------------------------------------------------------------
  clkgen : process
  begin
    while eod = '0' loop
      clk <= '0';
      wait for clk_period/2;
      clk <= '1';
      wait for clk_period/2;
    end loop;
    wait;
  end process;

--------------------------------------------------------------------------------
-- rstgen: generate reset signal
--------------------------------------------------------------------------------
  rstgen : process
  begin
    btn_rst <= '1';
    wait for 150 ms;
    btn_rst <= '0';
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
          string'("* Top Level Testbench *") & LF &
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
    checks.summary("Top level testbench");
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

  noisegen : process
    variable seed1     : positive := seed + 1;  -- seed may be 0
    variable seed2     : positive := seed + 2;
    variable rand_real : real;
  -- variable dcf_n, msf_n : std_logic;     -- noise mask
  begin
    if eod = '1' then wait; end if;                   -- finished
    uniform(seed1, seed2, rand_real);
    wait for clk_period/2+rand_real*noise_timescale;  -- 
    -- deterine noise mask
    dcf_n <= '0';
    msf_n <= '0';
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
  end process;


--------------------------------------------------------------------------------
-- write_out: write out results to a cap file
--------------------------------------------------------------------------------
  write_out : process
    file data_file     : text;
    variable data_line : line;
  begin
    file_open(data_file, test_out_filename, write_mode);
    write(data_line, string'("#year month day hour minute valid time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      hwrite(data_line, year);
      write(data_line, ' ');
      hwrite(data_line, month);
      write(data_line, ' ');
      hwrite(data_line, day);
      write(data_line, ' ');
      hwrite(data_line, hour);
      write(data_line, ' ');
      hwrite(data_line, minute);
      write(data_line, ' ');
      write(data_line, valid);
      write(data_line, ' ');
      write(data_line, now, unit => us);
      writeline(data_file, data_line);
      wait on eod, year, month, day, hour, minute, valid;
    end loop;
    file_close(data_file);
    wait;
  end process;

--------------------------------------------------------------------------------
-- time_check: every time marked valid must be the time that was broadcast,
-- and at least one minute must be decoded
--------------------------------------------------------------------------------
  time_check : process
    variable mins      : integer;
    variable n_decoded : natural := 0;
    variable l         : line;
  begin
    wait until rising_edge(valid) or minute'event or eod = '1';
    if eod = '1' then
      checks.check(n_decoded > 0, "no minutes were decoded");
      write(l, string'("Top level: ") & integer'image(n_decoded) & " minutes decoded");
      writeline(output, l);
      wait;
    end if;
    if valid = '1' then
      wait for 0 ns;                      -- let all the outputs update
      mins := (now - FIRST_TIME + 30 sec) / 60 sec;
      n_decoded := n_decoded + 1;
      checks.check(year(1) = 1 and year(0) = 5 and month(1) = 0 and month(0) = 9
                   and day(1) = 3 and day(0) = 0 and hour(1) = 1 and hour(0) = 9
                   and to_integer(minute(1)) * 10 + to_integer(minute(0)) = 50 + mins,
                   "decoded a wrong time at " & mstime(now) & ": expected 2015-09-30 19:"
                   & integer'image(50 + mins));
    end if;
  end process time_check;

end;
