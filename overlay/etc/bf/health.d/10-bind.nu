use bf
use bf-s6
bf env load -x

# Check that BIND is running - it isn't sent a query, because named.conf decides which addresses and ports it listens on
# and who may ask
def main [] { if not (bf-s6 svc is_up bind) { exit 1 } }
