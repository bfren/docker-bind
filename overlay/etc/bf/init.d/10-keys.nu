use bf
bf env load

# Create the directory for DNSSEC keys - BIND won't start if key-directory doesn't exist
def main [] { { ^s6-setuidgid named mkdir -p -m 0700 /var/lib/bind/keys } | bf handle }
