use std/assert
use bf


#======================================================================================================================
# installation
#======================================================================================================================

export def install__bind_matches_build [] {
    let build = with-env {BF_ETC: "/etc/bf"} { bf build | get BIND }
    let installed = ^named -v | parse --regex 'BIND (?<v>\d+\.\d+\.\d+)' | get v.0

    assert ($build | str starts-with $installed) $"BIND ($installed) should match the build ($build)"
}

export def install__tools_are_installed [] {
    for x in [dig named-checkconf named-checkzone rndc tsig-keygen] {
        assert (which $x | is-not-empty) $"($x) should be installed"
    }
}

export def install__named_is_in_group_1000_but_is_not_user_1000 [] {
    # see /tmp/install
    assert ("1000" in (^id -G named | str trim | split row " ")) "named should be in group 1000"
    assert ((^id -u named | str trim) != "1000") "named should not be user 1000"
}

export def install__has_no_rndc_key [] {
    assert not ("/etc/bind/rndc.key" | path exists) "a key in the image would be the same for everyone"
}


#======================================================================================================================
# named.conf
#======================================================================================================================

export def conf__is_valid_and_turns_recursion_off [] {
    let result = ^named-checkconf -p | complete

    assert equal 0 $result.exit_code $"named.conf should be valid: ($result.stdout)($result.stderr)"
    assert ($result.stdout =~ 'recursion no;')
}


#======================================================================================================================
# scripts
#======================================================================================================================

export def scripts__parse [] {
    let paths = [
        "/etc/bf/health.d/10-bind.nu"
        "/etc/bf/init.d/10-keys.nu"
        "/etc/s6-overlay/s6-rc.d/bind/run"
        "/etc/s6-overlay/s6-rc.d/bind/finish"
    ]
    for path in $paths {
        let result = ^$nu.current-exe --no-config-file --commands $"nu-check ($path)" | complete
        assert equal "true" ($result.stdout | str trim) $"($path) does not parse: ($result.stderr)"
    }
}
