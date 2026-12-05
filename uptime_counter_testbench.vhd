-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : uptime counter testbench
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams after Marc Eberhard
--------------------------------------------------------------------------------
-- Purpose:
-- Self Checking Testbench Example 
--------------------------------------------------------------------------------
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use STD.textio.all;
use WORK.util.all;

entity uptime_counter_testbench is
  generic (seed : integer := 1);
end uptime_counter_testbench;

architecture behav of uptime_counter_testbench is
  constant clk_freq     : positive := 12500;  --Hz
  constant gate_delay   : time     := 1 ns;
  constant max_err_msgs : positive := 20;
  constant width        : positive := 8;

  signal eod     : std_logic                            := '0';
  signal clk     : std_logic                            := '0';
  signal rst     : std_logic                            := '0';
  signal cnt     : std_logic_vector((width-1) downto 0) := (others => '0');
  signal cnt_exp : std_logic_vector((width-1)downto 0)  := (others => '0');
begin

  uut : entity WORK.uptime_counter
    generic map (
      gate_delay => gate_delay,
      width      => width)
    port map (
      clk => clk,
      rst => rst,
      cnt => cnt);

-------------------------------------------------------------------------------
-- clkgen: generate clock signal until eod
--------------------------------------------------------------------------------
  clkgen : process
    constant clk_period : time := 1000 ms/clk_freq;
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
  -- progress_report: print out progress to terminal
  --------------------------------------------------------------------------------
  progress_report : process
    variable l : line;
  begin
    write(l, LF & string'("* * * * * * * * * * * * *") & LF &
          string'("* Uptime Counter Testbench *") & LF &
          string'("* * * * * * * * * * * * *"));
    writeline(output, l);
    wait;
  end process;

--------------------------------------------------------------------------------
-- read_data: read test data from file
--------------------------------------------------------------------------------
  read_data : process
    file data_file     : text;
    variable data_line : line;
    variable rst_var   : std_logic;
    variable cnt_var   : std_logic_vector((width-1)downto 0);
    variable t_var     : time;
  begin
    file_open(data_file, "/home/willijar/Aston/teaching/modules/EE3DIS/practical/uptime_counter.dat", read_mode);
    readline(data_file, data_line);     -- ignore header line
    while not endfile(data_file) loop
      readline(data_file, data_line);
      read(data_line, rst_var);
      hread(data_line, cnt_var);
      read(data_line, t_var);
      if t_var > now then
        wait for t_var - now;
      end if;
      rst     <= transport rst_var after gate_delay;
      cnt_exp <= transport cnt_var after gate_delay;
    end loop;
    file_close(data_file);
    eod <= '1';
    wait;
  end process;

--------------------------------------------------------------------------------
-- write_results: write out results to file which can be analysed externally
--------------------------------------------------------------------------------
  write_results : process
    file data_file     : text;
    variable data_line : line;
  begin
    file_open(data_file, "uptime_counter.cap", write_mode);
    write(data_line, string'("#rst cnt time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      wait until falling_edge(clk);
      write(data_line, rst);
      write(data_line, ' ');
      hwrite(data_line, cnt);
      write(data_line, ' ');
      write(data_line, now, unit => us);
      writeline(data_file, data_line);
    end loop;
    file_close(data_file);
    wait;
  end process;

--------------------------------------------------------------------------------
-- check_errors: Count and check number of errors
--------------------------------------------------------------------------------

  check_errors : process
    variable errors : integer := 0;
  begin
    while (eod = '0') and (errors < max_err_msgs) loop
      wait on cnt_exp;
      if(cnt /= cnt_exp)then
        errors := errors+1;
        report "cnt=" &to_hstring(cnt)&", but should be "& to_hstring(cnt_exp) severity error;
      end if;
    end loop;

    if(errors = 1)then
      report "-- TEST FAILED (1 error) --" severity error;
    elsif (errors > 1) and (errors < max_err_msgs) then
      report "-- TEST FAILED (" & integer'image(errors) & " errors) --" severity error;
    elsif (errors > 1) then
      report "-- TEST FAILED (more than " & integer'image(max_err_msgs) & " errors --" severity error;
    else
      report "-- TEST PASSED --" severity note;
    end if;
    wait;
  end process;

end behav;
