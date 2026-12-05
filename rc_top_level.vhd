-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use WORK.util.all;

entity rc_top_level is
  port
    (
      clk     : in  std_logic;
      -- data inputs
      -- dcf     : in  std_logic;
      msf     : in  std_logic;
      -- user inputs
      -- sw      : in  std_logic_vector (1 downto 0);
      btn_rst : in  std_logic;
      -- display outputs
      led     : out std_logic_vector (4 downto 0);
      seg     : out std_logic_vector(6 downto 0);
      dp      : out std_logic;
      an      : out std_logic_vector(3 downto 0));
  -- specify that dri is input port for a synchoniser chain
  attribute IOB        : string;
  attribute IOB of msf : signal is "TRUE";
-- attribute IOB of dcf : signal is "TRUE";
end;

architecture arch of rc_top_level is

  signal rst                            : std_logic;
  signal clk_1kHz                       : std_logic;
  signal display_bcd                    : std_logic_vector(15 downto 0);
  signal display_dp                     : std_logic_vector(3 downto 0);
  -- ip_filter signals
  signal msf_r, msf_f                   : std_logic;
  -- sync signals
  signal tr_sync, sec_sync              : std_logic;
  -- sample signals
  signal data_sample                    : byte;
  signal tr_samp, sec_samp              : std_logic;
  -- msf symbol signals
  signal lvl                            : byte;
  signal wr                             : std_logic;
  signal mm, ba, bb, er                 : std_logic;
  -- msf decode signals 
  signal valid                          : std_logic;
  signal year, month, day, hour, minute : bcd_digit_vector(1 downto 0);
begin
  -- Reset Logic
  reset_logic_unit : entity WORK.reset_logic
    port map (clk => clk, en => btn_rst, rst => rst);

  -- 7 seg display and 1kHz driver
  clk_1kHz_unit : entity work.clk_prescaler
    generic map (n => (SYS_CLK_FREQ / 1 kHz))
    port map (clk  => clk, clk_div => clk_1kHz);

  display_unit : entity work.display
    port map (
      clk      => clk,
      clk_en   => clk_1kHz,
      segments => seg,
      dp       => dp,
      anodes   => an,
      bcd      => display_bcd,
      dp_on    => display_dp);

  -- rc units in turn
  ip_filter_unit : entity work.ip_filter
    generic map (
      clk_freq    => SYS_CLK_FREQ,
      ip_pipe_len => 2,
      ip_delay    => IP_DELAY)
    port map (
      clk => clk,
      rst => rst,
      dri => msf,
      dro => msf_r,
      dfo => msf_f);

  sync_unit : entity work.rc_sync
    generic map (
      clk_freq => SYS_CLK_FREQ,
      ip_delay => IP_DELAY)
    port map (
      clk => clk,
      rst => rst,
      dfi => msf_f,
      tr  => tr_sync,
      so  => sec_sync);

  sample_unit : entity work.rc_sample
    generic map (clk_freq => SYS_CLK_FREQ)
    port map(
      clk => clk,
      rst => rst,
      di  => msf_r,
      tri => tr_sync,
      si  => sec_sync,
      do  => data_sample,
      tro => tr_samp,
      so  => sec_samp);

  symbol_unit : entity work.msf_symbols
    generic map (clk_freq => SYS_CLK_FREQ)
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

  decode_unit : entity work.msf_decode
    generic map (clk_freq => SYS_CLK_FREQ)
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

  -- setup outputs
  led(0)      <= valid;
  led(1)      <= msf_f;
  led(2)      <= mm;
  led(3)      <= ba;
  led(4)      <= bb;
  display_bcd <= std_logic_vector(hour(1)) & std_logic_vector(hour(0)) &
                 std_logic_vector(minute(1)) & std_logic_vector(minute(0));
  display_dp <= "0100";

end arch;
