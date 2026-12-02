# Reference traces

This branch holds a known-good output trace for each stage of the FurtherVHDL radio clock receiver. They were made
from working designs, with the same captured data (`rc_data.cap`) as the practical and a fixed noise seed.

Each stage normally reads the output of the stage before it, so a bug in one stage can stop you testing the next.
Use these traces to test a stage on its own, from known-good input. Don't copy them into your work: from the main
branch of your repository, run

```
task get-reference
```

which copies them into a `reference/` folder that is not committed. Then run a stage on one, for example

```
task rc_sample.cap INPUT=reference/rc_sync.cap
```

| Trace | Produced by | Use it as the input of |
| --- | --- | --- |
| `reference/ip_filter.cap` | `ip_filter` | `rc_sync` |
| `reference/rc_sync.cap` | `rc_sync` | `rc_sample` |
| `reference/rc_sample.cap` | `rc_sample` | `msf_symbols` (`task rc_symbols.cap`) |
| `reference/rc_symbols.cap` | `msf_symbols` and `dcf_symbols` | `msf_decode` |
| `reference/msf_decode.cap` | `msf_decode` | (the decoded times, for comparison) |

You can also plot a reference trace next to your own to compare them. Your own traces will differ in detail, because
your testbench adds noise from a seed made from your user name.
