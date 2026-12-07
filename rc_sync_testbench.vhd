-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : rc_sync testbench
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- Test rc_sync entity, reading test data from ip_filter cap file and writing
-- outputs to a cap file
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use STD.textio.all;
use WORK.util.all;

entity rc_sync_testbench is
  generic (
    test_in_filename  : string    := "ip_filter.cap";  -- input test data
    test_out_filename : string    := "rc_sync.cap";  -- filename for output data
    clk_freq          : frequency := SIM_CLK_FREQ;   -- system clock frequency
    ip_delay          : time      := IP_DELAY;  --  how long to filter io for 
    seed              : integer   := 1;         -- random seed
    max_jitter        : time      := MAX_JITTER      -- max acceptable jitter
    );
end;

architecture impl of rc_sync_testbench is
  shared variable checks : checker;      -- counts the checks and failures
  constant CLK_PERIOD : time := (1 sec)/(clk_freq/1 Hz);

  signal eod : std_logic := '0';        -- end of file
  signal clk : std_logic := '0';        -- system clock
  signal rst : std_logic := '0';        -- reset

  -- dcf
  signal dcf_s  : std_logic := '0';     -- raw signal
  signal dcf_f  : std_logic := '0';     -- filtered signal
  signal dcf_tr : std_logic := '0';     -- sample trigger pulse
  signal dcf_so : std_logic := '0';     -- second period start trigger

  -- msf
  signal msf_s  : std_logic := '0';     -- raw signal
  signal msf_f  : std_logic := '0';     -- filtered signal
  signal msf_tr : std_logic := '0';     -- sample trigger pulse
  signal msf_so : std_logic := '0';     -- second period start trigger

  signal msf_r, dcf_r : std_logic := '0';  -- original data for viewing on waveform

begin

  dcf_rc_sync_uut : entity WORK.rc_sync
    generic map (clk_freq => clk_freq, ip_delay => ip_delay)
    port map
    (
      clk => clk,
      rst => rst,
      dfi => dcf_f,
      tr  => dcf_tr,
      so  => dcf_so);

  uut : entity WORK.rc_sync
    generic map (clk_freq => clk_freq, ip_delay => ip_delay)
    port map
    (
      clk => clk,
      rst => rst,
      dfi => msf_f,
      tr  => msf_tr,
      so  => msf_so);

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

-------------------------------------------------------------------------------
-- progress_report: print out progress to terminal
--------------------------------------------------------------------------------
  progress_report : process
    variable t : time := now;
    variable l : line;
  begin
    write(l, LF & string'("* * * * * * * * * * *") & LF &
          string'("* RC Sync Testbench *") & LF &
          string'("* * * * * * * * * * *"));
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
    checks.summary("RC sync testbench");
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
    write(data_line, string'("#dcf_s dcf_tr dcf_so msf_s msf_tr msf_so time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      wait on eod, dcf_s, dcf_tr, dcf_so, msf_s, msf_tr, msf_so;
      write(data_line, dcf_s);
      write(data_line, ' ');
      write(data_line, dcf_tr);
      write(data_line, ' ');
      write(data_line, dcf_so);
      write(data_line, ' ');
      write(data_line, msf_s);
      write(data_line, ' ');
      write(data_line, msf_tr);
      write(data_line, ' ');
      write(data_line, msf_so);
      write(data_line, ' ');
      write(data_line, now, unit => us);
      writeline(data_file, data_line);
    end loop;
    file_close(data_file);
    wait;
  end process;

--------------------------------------------------------------------------------
-- read_data: read filtered test data from file
--------------------------------------------------------------------------------
  read_data : process
    file data_file                                 : text;
    variable data_line                             : line;
    variable dcf_fi, msf_fi, dcf_si, msf_si, dummy : std_logic;
    variable t_var                                 : time;
  begin
    file_open(data_file, test_in_filename, read_mode);
    readline(data_file, data_line);     -- ignore header line
    while not endfile(data_file) loop
      readline(data_file, data_line);
      read(data_line, dummy);           -- dcf_c ignored
      read(data_line, dcf_si);          -- dcf_s
      read(data_line, dcf_fi);          -- dcf_f
      read(data_line, dummy);           -- msf_c ignored
      read(data_line, msf_si);          -- msf_s
      read(data_line, msf_fi);          -- msf_f
      read(data_line, t_var);
      if t_var > now then
        wait for t_var - now;
      end if;
      dcf_s <= dcf_si;
      msf_s <= msf_si;
      dcf_f <= dcf_fi;
      msf_f <= msf_fi;
    end loop;
    file_close(data_file);
    eod <= '1';
    wait;
  end process;

--------------------------------------------------------------------------------
-- second_test_proc: while the signal is clean, every second marker (a rising edge
-- of msf_s after at least 300 ms of zeros) must give one 'so' within MAX_JITTER,
-- and every 'so' must come at a second marker. Checking starts 3 s after reset,
-- once the design has had a second marker to lock on to.
--------------------------------------------------------------------------------
  second_test_proc : process(clk)
    constant MIN_GAP    : time    := 300 ms;  -- zeros before a second marker
    variable zero_since : time    := 0 ns;    -- when msf_s last went low
    variable marker_t   : time    := 0 ns;    -- last second marker
    variable so_t       : time    := 0 ns;    -- last 'so' pulse
    variable marker_due : boolean := false;   -- a marker is waiting for its 'so'
    variable so_due     : boolean := false;   -- an 'so' is waiting for its marker
    variable s_last     : std_logic := '0';
    variable so_last    : std_logic := '0';
  begin
    if rising_edge(clk) then
      if rst = '0' and now > 3 sec and now < DROPOUT_PERIOD.start then
        if msf_s = '1' and s_last = '0' and now - zero_since >= MIN_GAP then  -- a second marker
          if so_due and now - so_t <= max_jitter then
            checks.check(true, "");
            so_due := false;
          else
            marker_t   := now;
            marker_due := true;
          end if;
        end if;
        if msf_so = '1' and so_last = '0' then
          if marker_due and now - marker_t <= max_jitter then
            checks.check(true, "");
            marker_due := false;
          else
            so_t   := now;
            so_due := true;
          end if;
        end if;
        if marker_due and now - marker_t > max_jitter then
          checks.check(false, "no 'so' within MAX_JITTER of the second marker at " & mstime(marker_t));
          marker_due := false;
        end if;
        if so_due and now - so_t > max_jitter then
          checks.check(false, "'so' at " & mstime(so_t)
                       & " is not within MAX_JITTER of a second marker (the start of a second)");
          so_due := false;
        end if;
      end if;
      if msf_s = '1' then
        zero_since := now;
      end if;
      s_last  := msf_s;
      so_last := msf_so;
    end if;
  end process second_test_proc;

--------------------------------------------------------------------------------
-- lock_test_proc: once the signal has been lost for longer than max_unsync_duration
-- (2 s, the rc_sync default), 'tr' and 'so' must stay low until the signal returns
--------------------------------------------------------------------------------
  lock_test_proc : process(clk)
    constant MAX_UNSYNC_DURATION : time := 2 sec;
    variable checked : boolean := false;
  begin
    if rising_edge(clk) then
      if now > DROPOUT_PERIOD.start + MAX_UNSYNC_DURATION + 500 ms and now < DROPOUT_PERIOD.stop then
        if msf_tr = '1' or msf_so = '1' then
          checks.check(false, "'tr' or 'so' pulse at " & mstime(now) & ", but the signal was lost at "
                       & mstime(DROPOUT_PERIOD.start) & ": after max_unsync_duration without a second"
                       & " marker, 'tr' and 'so' should stop");
        elsif not checked then
          checks.check(true, "");
          checked := true;
        end if;
      end if;
    end if;
  end process lock_test_proc;

--------------------------------------------------------------------------------
-- test_proc: Run self tests (using msf data)
--------------------------------------------------------------------------------
  test_proc : process(msf_tr, msf_so, msf_f, msf_s)
    variable tr_rise, tr_fall, f_rise, f_fall,
      s_rise, s_fall, so_rise, so_fall : time;
    variable diff        : time;
    variable diff_cycles : real;
    constant TR_PERIOD   : time := 100 ms;
  begin

    -- tests that can be done with have clean signal only
    if now < dropout_period.start then
      -- we don't which which edge arrives first so -- 
      if rising_edge(msf_so) then
        if (now-s_rise) < TR_PERIOD then
          checks.check(((now-s_rise) <= max_jitter),
            "so edge not within MAX_JITTER of signal edge: offset=" &mstime(now-s_rise));
        end if;
      end if;
      if rising_edge(msf_s) and so_rise > 0 ms then
        if (now-so_rise) < TR_PERIOD then
          checks.check(((now-so_rise) <= max_jitter),
            "so edge not within MAX_JITTER of signal edge: offset=" &mstime(now-so_rise));
        end if;
      end if;
    end if;

    -- tests that can be done with noisy signal
    if rising_edge(msf_tr) then
      if tr_rise > 0 ms and (now < dropout_period.start or now > (dropout_period.stop + 2 sec)) then
        checks.check((abs((now-tr_rise)-TR_PERIOD) <= max_jitter),
          "'tr' pulse period of "&mstime(now-tr_rise) &" outside MAX_JITTER");
      end if;
    elsif falling_edge(msf_tr) then
      checks.check(((now-tr_rise) = CLK_PERIOD),
        "'tr' pulse not one clk period long");
    end if;
    if rising_edge(msf_so) then
      checks.check(rising_edge(msf_tr),
        "'so' pulse not synchronised with tr pulse");
    elsif falling_edge(msf_so) then
      checks.check(((now-so_rise) = CLK_PERIOD),
        "'so' pulse not one clk period long");
    end if;

    -- record the rising and falling edge of signals
    if rising_edge(msf_f) then
      f_rise := now;
    elsif falling_edge(msf_f) then
      f_fall := now;
    end if;
    if rising_edge(msf_s) then
      s_rise := now;
    elsif falling_edge(msf_s) then
      s_fall := now;
    end if;
    if rising_edge(msf_tr) then
      tr_rise := now;
    elsif falling_edge(msf_tr) then
      tr_fall := now;
    end if;
    if rising_edge(msf_so) then
      so_rise := now;
    elsif falling_edge(msf_so) then
      so_fall := now;
    end if;
  end process;

  --------------------------------------------------------------------------------
-- read_data: read original data from cap file to compare with results
--------------------------------------------------------------------------------
  read_rc_data : process
    file data_file          : text;
    variable data_line      : line;
    variable dcf_rd, msf_rd : std_logic;
    variable t_var          : time;
  begin
    file_open(data_file, "rc_data.cap", read_mode);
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
    wait;
  end process;

end;
