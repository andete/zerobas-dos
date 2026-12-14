# keeps a ctlc_path output readable: the summary lines, and the first 120 lines of each machine's in-order list
# (after the Ctrl-C the exerciser's row stays 1, so the list runs on through COMMAND.COM until the timeout)
/^===== /     { n = -1 }
/^   (X[KPD]|RD) / { next }                      # the probe's raw echo of its log: the lists below carry it
/in order/    { n = 0; print; next }
n >= 0 && /^     (X[KPD]|RD) / { n++; if (n <= 120) print; else if (n == 121) print "     ... (cut: the list goes on until the timeout)"; next }
              { print }
