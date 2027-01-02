// app-zoxide core: a frecency-ranked directory jumper. It stores directory
// visits in a checksummed database, ranks matches by frequency and recency,
// resolves partial queries, provides a line-oriented interactive picker, and
// generates bash/zsh/fish hooks. Legacy zoxide "path|rank|timestamp" files are
// migrated automatically; corrupt files are quarantined and rebuilt.
module AppZoxide
    constant APP_NAME to "app-zoxide"
    constant APP_VERSION to "0.1.0"
    constant DB_FORMAT to "app-zoxide-db"
    constant DB_VERSION to 1
    constant DEFAULT_DB to ".zoxide.db"
    constant BACKUP_SUFFIX to ".bak"
    constant CORRUPT_SUFFIX to ".corrupt."
    constant MAX_DB_BYTES to 16777216
    constant MAX_ENTRIES to 100000
    constant MAX_RANK to 1000000000000
    constant MAX_SEARCH_RESULTS to 100000
    constant HOUR_SECONDS to 3600
    constant DEFAULT_SCORE_INCREMENT to 1
    constant DEFAULT_HOOK_COMMAND to "zoxide"
    constant LEGACY_SEPARATOR to "|"
    constant DOLLAR_MARKER to "@@ZXDOLLAR@@"
    constant SHELL_BASH to "bash"
    constant SHELL_ZSH to "zsh"
    constant SHELL_FISH to "fish"
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant MAX_TOKEN_LENGTH to 128
    constant MAX_EXCLUDE_BYTES to 1048576
    constant MAX_EXCLUDE_PATTERNS to 2048
    constant MAX_EXCLUDE_PATTERN to 4096
    constant MAX_LEGACY_LINES to 200000
    constant MAX_REGEX_PATTERN to 512
    constant MAX_REGEX_QUANTIFIER to 16
    constant MAX_REGEX_QUANTIFIERS to 2
    constant MAX_REGEX_NFA_STATES to 16384
    constant MAX_GLOB_STEPS to 200000
    constant MAX_EXCLUSION_BUDGET_STEPS to 500000
    constant MAX_EXCLUSION_BUDGET_BYTES to 2097152
    constant MAX_EXCLUSION_PAIRS to 20000
    constant MAX_QUERY_BYTES to 4096
    constant MAX_PATH_LENGTH to 4096
    constant MAX_PICKER_KEY_LENGTH to 2048
    constant MAX_PICKER_QUERY_LENGTH to 2048
    constant MAX_PICKER_KEYS to 10000
    constant MAX_PICKER_WORK_STEPS to 2000000
    constant MAX_DECIMAL_INTEGER_DIGITS to 32
    constant MAX_LINE_MODE_INPUTS to 512
    constant MAX_LINE_MODE_BYTES to 65536
    constant MAX_LEGACY_LINE_BYTES to 16384
    constant MAX_EXPORT_BYTES to 16777216
    constant MAX_LOCK_BYTES to 4096
    constant MAX_STREAM_LINE_BYTES to 16777216
    constant MAX_STREAM_TOTAL_BYTES to 1073741824
    constant INTEGRITY_DOMAIN to "app-zoxide-db:v1:"
    constant LOCK_SUFFIX to ".lock"
    constant LOCK_ATTEMPTS to 25
    constant LOCK_SLEEP_SECONDS to 0.01
    constant MAX_HMAC_BYTES to 16781312
    constant MAX_HMAC_KEY_BYTES to 4096
    constant MAX_FD_SCAN_ENTRIES to 128
    constant NUL_BYTE to bytes.text([0])
    constant BACKSLASH_TEXT to bytes.text([92])
    constant NEWLINE_TEXT to bytes.text([10])
    constant CR_TEXT to bytes.text([13])
    // Explicit in-process test provider. There is deliberately no filesystem,
    // environment variable, command-line, or auto-bootstrap activation: the
    // production CLI never calls these functions and always sees `nothing`, so
    // real `path.lstat` and `/proc` metadata are used and fail closed. Tests
    // opt in by calling these functions directly from their own process.
    to zx_test_provider_ensure()
        try
            set zx_tpe_probe to zx_test_os_provider
        catch zx_tpe_problem
            set zx_test_os_provider to nothing
            set zx_test_os_provider_cache to nothing
        end
        try
            set zx_tpe_cache_probe to zx_test_os_provider_cache
        catch zx_tpe_cache_problem
            set zx_test_os_provider_cache to nothing
        end
        try
            set zx_tpe_pcache_probe to zx_provider_psp_cache
        catch zx_tpe_pcache_problem
            set zx_provider_psp_cache to {}
            set zx_provider_ppt_cache to {}
            set zx_provider_pure_cache to {}
            set zx_provider_home_cache to {}
        end
        give back nothing
    end
    to zx_test_os_provider_get()
        zx_test_provider_ensure()
        give back zx_test_os_provider
    end
    to zx_test_os_provider_set(provider)
        zx_test_provider_ensure()
        if provider is nothing then
            set zx_test_os_provider to nothing
            set zx_test_os_provider_cache to nothing
            set zx_provider_psp_cache to {}
            set zx_provider_ppt_cache to {}
            set zx_provider_pure_cache to {}
            set zx_provider_home_cache to {}
            give back yes
        end
        if not is_record(provider) then
            give back no
        end
        set zx_provider_psp_cache to {}
        set zx_provider_ppt_cache to {}
        set zx_provider_pure_cache to {}
        set zx_provider_home_cache to {}
        set zx_test_os_provider to provider
        // Materialize every provider field once for the hot lstat/metadata
        // path. Missing fields keep their established defaults; the original
        // provider record remains untouched for callers.
        set zx_tsp_uid_raw to zx_get(provider, "uid", nothing)
        set zx_tsp_uid_num to zx_int_in_range(zx_tsp_uid_raw, 0, 4294967295)
        set zx_tsp_uid_text to ""
        if zx_tsp_uid_num is not nothing then
            set zx_tsp_uid_text to to_text(zx_tsp_uid_num)
        end
        set zx_tsp_now_raw to zx_get(provider, "now", nothing)
        set zx_tsp_now_num to zx_int_in_range(zx_tsp_now_raw, 0, MAX_SAFE_INTEGER)
        set zx_tsp_pids to zx_get(provider, "pids", {})
        if not is_record(zx_tsp_pids) then
            set zx_tsp_pids to {}
        end
        set zx_tsp_inodes to zx_get(provider, "inodes", nothing)
        set zx_tsp_inodes_active to no
        if zx_tsp_inodes is not nothing and is_record(zx_tsp_inodes) then
            if length(keys(zx_tsp_inodes)) > 0 then
                set zx_tsp_inodes_active to yes
            end
        end
        set zx_tsp_devs to zx_get(provider, "devs", nothing)
        set zx_tsp_devs_active to no
        if zx_tsp_devs is not nothing and is_record(zx_tsp_devs) then
            if length(keys(zx_tsp_devs)) > 0 then
                set zx_tsp_devs_active to yes
            end
        end
        set zx_test_os_provider_cache to {
            root: zx_get(provider, "root", ""),
            home: zx_get(provider, "home", ""),
            uid: zx_get(provider, "uid", nothing),
            uid_text: zx_tsp_uid_text,
            file_mode: zx_get(provider, "file_mode", nothing),
            dir_mode: zx_get(provider, "dir_mode", nothing),
            umask: zx_get(provider, "umask", nothing),
            current_pid: zx_get(provider, "current_pid", nothing),
            current_start: zx_get(provider, "current_start", nothing),
            now: zx_get(provider, "now", nothing),
            now_num: zx_tsp_now_num,
            pids: zx_tsp_pids,
            symlinks: zx_list_or(zx_get(provider, "symlinks", [])),
            directories: zx_list_or(zx_get(provider, "directories", [])),
            writable_directories: zx_list_or(zx_get(provider, "writable_directories", [])),
            inodes: zx_tsp_inodes,
            inodes_active: zx_tsp_inodes_active,
            devs: zx_tsp_devs,
            devs_active: zx_tsp_devs_active
        }
        give back yes
    end
    to zx_test_os_provider_default(root)
        if not is_text(root) or root is "" or text.starts_with(root, "/") is no or zx_text_has_control(root) or text.contains(root, NUL_BYTE) then
            give back no
        end
        set zx_pd_provider to {
            root: root,
            home: root,
            uid: 1001,
            file_mode: 384,
            dir_mode: 448,
            umask: "0077",
            current_pid: 4242,
            current_start: 700,
            now: 5000,
            pids: {},
            symlinks: [],
            directories: [],
            inodes: {},
            devs: {}
        }
        if zx_test_os_provider_set(zx_pd_provider) is no then
            give back no
        end
        give back yes
    end

    // ---- Small record and text helpers -----------------------------------
    to zx_record_or(zx_ro_value)
        if is_record(zx_ro_value) then
            give back zx_ro_value
        end
        give back {}
    end
    to zx_get(zx_g_value, zx_g_name, zx_g_fallback)
        if not is_record(zx_g_value) then
            give back zx_g_fallback
        end
        set zx_g_found to nothing
        try
            set zx_g_found to collections.field(zx_g_value, zx_g_name)
        catch zx_g_missing
            give back zx_g_fallback
        end
        if zx_g_found is not nothing then
            give back zx_g_found
        end
        give back zx_g_fallback
    end
    to zx_list_or(zx_lo_value)
        if is_list(zx_lo_value) then
            give back zx_lo_value
        end
        give back []
    end
    to zx_text_or(zx_to_value, zx_to_fallback)
        if is_text(zx_to_value) then
            give back zx_to_value
        end
        if is_number(zx_to_value) then
            give back to_text(zx_to_value)
        end
        give back zx_to_fallback
    end
    to zx_finite_number(zx_fn_value)
        if is_number(zx_fn_value) is no then
            give back no
        end
        try
            if zx_fn_value is not zx_fn_value then
                give back no
            end
            set zx_fn_diff to zx_fn_value - zx_fn_value
            if is_number(zx_fn_diff) is no or zx_fn_diff is not 0 then
                give back no
            end
        catch zx_fn_problem
            give back no
        end
        if zx_fn_value > MAX_SAFE_INTEGER or zx_fn_value < 0 - MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end
    to zx_strict_decimal_integer_text(zx_sdi_value)
        if not is_text(zx_sdi_value) then
            give back no
        end
        set zx_sdi_clean to zx_sdi_value
        if zx_sdi_clean is "" or length(zx_sdi_clean) > MAX_DECIMAL_INTEGER_DIGITS then
            give back no
        end
        try
            if regex.is_match(zx_sdi_clean, "\\A-?[0-9]+\\z") is no then
                give back no
            end
            give back yes
        catch zx_sdi_regex_problem
        end
        set zx_sdi_i to 0
        if zx_char_at(zx_sdi_clean, 0) is "-" then
            if length(zx_sdi_clean) <= 1 then
                give back no
            end
            set zx_sdi_i to 1
        end
        while zx_sdi_i < length(zx_sdi_clean)
            if text.index_of("0123456789", zx_char_at(zx_sdi_clean, zx_sdi_i)) is nothing then
                give back no
            end
            set zx_sdi_i to zx_sdi_i + 1
        end
        give back yes
    end
    to zx_number_or(zx_no_value, zx_no_fallback)
        if is_number(zx_no_value) then
            if zx_finite_number(zx_no_value) is yes then
                give back zx_no_value
            end
            give back zx_no_fallback
        end
        if is_text(zx_no_value) then
            if zx_strict_decimal_integer_text(zx_no_value) is no then
                give back zx_no_fallback
            end
            set zx_no_clean to text.trim(zx_no_value)
            if zx_no_clean is not "" then
                set zx_no_parsed to nothing
                try
                    set zx_no_parsed to to_number(zx_no_clean)
                catch error
                    give back zx_no_fallback
                end
                if is_number(zx_no_parsed) and zx_finite_number(zx_no_parsed) is yes then
                    give back zx_no_parsed
                end
            end
        end
        give back zx_no_fallback
    end
    to zx_int_value(zx_iv_value)
        // Fast numeric path avoids three nested helper calls per integer
        // validation, which is a hot path for every normalized entry/field.
        if is_number(zx_iv_value) then
            try
                if zx_iv_value is not zx_iv_value then
                    give back nothing
                end
                if zx_iv_value > MAX_SAFE_INTEGER or zx_iv_value < 0 - MAX_SAFE_INTEGER then
                    give back nothing
                end
                set zx_iv_floor to floor(zx_iv_value)
            catch zx_iv_problem
                give back nothing
            end
            if is_number(zx_iv_floor) is no or zx_iv_floor is not zx_iv_value then
                give back nothing
            end
            give back zx_iv_floor
        end
        set zx_iv_num to zx_number_or(zx_iv_value, nothing)
        if is_number(zx_iv_num) is no then
            give back nothing
        end
        set zx_iv_floor to nothing
        try
            set zx_iv_floor to floor(zx_iv_num)
        catch zx_iv_problem
            give back nothing
        end
        if is_number(zx_iv_floor) is no or zx_finite_number(zx_iv_floor) is no then
            give back nothing
        end
        if zx_iv_floor is not zx_iv_num then
            give back nothing
        end
        give back zx_iv_floor
    end
    to zx_int_or(zx_io_value, zx_io_fallback)
        set zx_io_parsed to zx_int_value(zx_io_value)
        if zx_io_parsed is nothing then
            give back zx_io_fallback
        end
        give back zx_io_parsed
    end
    to zx_valid_read_limit(zx_vrl_value)
        // Bounded readers accept only finite non-negative integer byte caps up
        // to the absolute stream-line ceiling. NaN, infinities, fractional
        // numbers, strings, negatives and oversized limits are rejected before
        // any comparison so they can never bypass a size check.
        if is_number(zx_vrl_value) is no then
            give back nothing
        end
        if zx_finite_number(zx_vrl_value) is no then
            give back nothing
        end
        if zx_vrl_value < 0 or zx_vrl_value > MAX_STREAM_LINE_BYTES then
            give back nothing
        end
        set zx_vrl_floor to nothing
        try
            set zx_vrl_floor to floor(zx_vrl_value)
        catch zx_vrl_problem
            give back nothing
        end
        if is_number(zx_vrl_floor) is no or zx_vrl_floor is not zx_vrl_value then
            give back nothing
        end
        give back zx_vrl_floor
    end
    to zx_non_negative(zx_nn_value)
        set zx_nn_parsed to zx_int_value(zx_nn_value)
        if zx_nn_parsed is nothing then
            give back 0
        end
        if zx_nn_parsed < 0 then
            give back 0
        end
        if zx_nn_parsed > MAX_SAFE_INTEGER then
            give back MAX_SAFE_INTEGER
        end
        give back zx_nn_parsed
    end
    to zx_int_in_range(zx_ir_value, zx_ir_min, zx_ir_max)
        if is_number(zx_ir_value) then
            try
                if zx_ir_value is not zx_ir_value then
                    give back nothing
                end
                if zx_ir_value < zx_ir_min or zx_ir_value > zx_ir_max then
                    give back nothing
                end
                set zx_ir_fast to floor(zx_ir_value)
            catch zx_ir_problem
                give back nothing
            end
            if is_number(zx_ir_fast) is no or zx_ir_fast is not zx_ir_value then
                give back nothing
            end
            give back zx_ir_fast
        end
        set zx_ir_parsed to zx_int_value(zx_ir_value)
        if zx_ir_parsed is nothing then
            give back nothing
        end
        if zx_ir_parsed < zx_ir_min or zx_ir_parsed > zx_ir_max then
            give back nothing
        end
        give back zx_ir_parsed
    end
    to zx_max_num(zx_mx_left, zx_mx_right)
        if zx_mx_left > zx_mx_right then
            give back zx_mx_left
        end
        give back zx_mx_right
    end
    to zx_byte_length(zx_bl_value)
        if not is_text(zx_bl_value) then
            set zx_bl_value to to_text(zx_bl_value)
        end
        give back length(bytes.from_text(zx_bl_value))
    end
    to zx_split_lines(zx_sl_value)
        if not is_text(zx_sl_value) then
            give back []
        end
        if zx_sl_value is "" then
            give back []
        end
        give back text.split(zx_sl_value, "\n")
    end
    to zx_char_at(zx_ca_value, zx_ca_index)
        if zx_ca_index < 0 or zx_ca_index >= length(zx_ca_value) then
            give back ""
        end
        give back text.slice(zx_ca_value, zx_ca_index, 1)
    end
    to zx_cp_is_control(zx_cc_cp)
        if not is_number(zx_cc_cp) then
            give back yes
        end
        if zx_cc_cp < 0 or zx_cc_cp > 1114111 then
            give back yes
        end
        if zx_cc_cp < 32 or zx_cc_cp is 127 then
            give back yes
        end
        if zx_cc_cp >= 128 and zx_cc_cp <= 159 then
            give back yes
        end
        // Complete deterministic Unicode Cc/Cf/Zl/Zp/noncharacter/surrogate
        // ranges (Unicode 16.0): format controls, bidi overrides/isolates,
        // zero-width characters, tag characters, and line/paragraph separators.
        if zx_cc_cp >= 55296 and zx_cc_cp <= 57343 then
            give back yes
        end
        if zx_cc_cp >= 64976 and zx_cc_cp <= 65007 then
            give back yes
        end
        // Noncharacters at the end of every Unicode plane (U+nFFFE/U+nFFFF).
        if zx_cc_cp % 65536 >= 65534 then
            give back yes
        end
        if zx_cc_cp is 173 or zx_cc_cp is 1564 or zx_cc_cp is 1757 or zx_cc_cp is 1807 or zx_cc_cp is 6158 then
            give back yes
        end
        if zx_cc_cp >= 1536 and zx_cc_cp <= 1541 then
            give back yes
        end
        if zx_cc_cp >= 2192 and zx_cc_cp <= 2193 then
            give back yes
        end
        if zx_cc_cp is 2274 then
            give back yes
        end
        if zx_cc_cp >= 8203 and zx_cc_cp <= 8204 then
            give back yes
        end
        // U+200D ZERO WIDTH JOINER is intentionally permitted so emoji and
        // other joined grapheme clusters survive picker/query sanitization.
        if zx_cc_cp >= 8206 and zx_cc_cp <= 8207 then
            give back yes
        end
        if zx_cc_cp >= 8232 and zx_cc_cp <= 8238 then
            give back yes
        end
        if zx_cc_cp >= 8288 and zx_cc_cp <= 8292 then
            give back yes
        end
        if zx_cc_cp >= 8294 and zx_cc_cp <= 8303 then
            give back yes
        end
        if zx_cc_cp is 65279 then
            give back yes
        end
        if zx_cc_cp >= 65529 and zx_cc_cp <= 65535 then
            give back yes
        end
        if zx_cc_cp is 69821 or zx_cc_cp is 69837 then
            give back yes
        end
        if zx_cc_cp >= 78896 and zx_cc_cp <= 78911 then
            give back yes
        end
        if zx_cc_cp >= 113824 and zx_cc_cp <= 113827 then
            give back yes
        end
        if zx_cc_cp >= 119155 and zx_cc_cp <= 119162 then
            give back yes
        end
        if zx_cc_cp is 917505 then
            give back yes
        end
        if zx_cc_cp >= 917536 and zx_cc_cp <= 917631 then
            give back yes
        end
        give back no
    end
    to zx_valid_aggregate_limit(zx_val_value)
        // Aggregate stream caps may exceed the per-line ceiling (the line
        // ceiling is enforced independently on every next_line result), but
        // they still reject non-finite, fractional, negative, string or
        // absurdly oversized values before any byte accounting.
        if is_number(zx_val_value) is no then
            give back nothing
        end
        if zx_finite_number(zx_val_value) is no then
            give back nothing
        end
        if zx_val_value < 0 or zx_val_value > MAX_STREAM_TOTAL_BYTES then
            give back nothing
        end
        set zx_val_floor to nothing
        try
            set zx_val_floor to floor(zx_val_value)
        catch zx_val_problem
            give back nothing
        end
        if is_number(zx_val_floor) is no or zx_val_floor is not zx_val_value then
            give back nothing
        end
        give back zx_val_floor
    end
    to zx_read_handle_bounded_text(zx_rhbt_handle, zx_rhbt_limit)
        // Read an already-opened line handle with an aggregate byte cap so the
        // caller controls descriptor identity and cleanup on every branch.
        set zx_rhbt_result to {ok: no, text: "", too_large: no}
        if zx_rhbt_handle is nothing then
            give back zx_rhbt_result
        end
        set zx_rhbt_valid to zx_valid_aggregate_limit(zx_rhbt_limit)
        if zx_rhbt_valid is nothing then
            give back zx_rhbt_result
        end
        set zx_rhbt_limit to zx_rhbt_valid
        set zx_rhbt_lines to []
        set zx_rhbt_bytes to 0
        set zx_rhbt_failed to no
        set zx_rhbt_too_large to no
        set zx_rhbt_keep to yes
        while zx_rhbt_keep is yes
            set zx_rhbt_line to nothing
            try
                set zx_rhbt_line to files.next_line(zx_rhbt_handle)
            catch zx_rhbt_problem
                set zx_rhbt_failed to yes
                set zx_rhbt_keep to no
            end
            if zx_rhbt_failed is no then
                if zx_rhbt_line is nothing then
                    set zx_rhbt_keep to no
                else if is_text(zx_rhbt_line) is no then
                    set zx_rhbt_failed to yes
                    set zx_rhbt_keep to no
                else
                    set zx_rhbt_line_bytes to zx_byte_length(zx_rhbt_line)
                    // Hard per-line ceiling: reject a single line as soon as
                    // it exceeds the caller cap or the runtime line ceiling,
                    // before accounting for it or retaining any content.
                    if zx_rhbt_line_bytes > zx_rhbt_limit or zx_rhbt_line_bytes > MAX_STREAM_LINE_BYTES then
                        set zx_rhbt_failed to yes
                        set zx_rhbt_too_large to yes
                        set zx_rhbt_keep to no
                    else
                        if length(zx_rhbt_lines) > 0 then
                            set zx_rhbt_bytes to zx_rhbt_bytes + 1
                        end
                        set zx_rhbt_bytes to zx_rhbt_bytes + zx_rhbt_line_bytes
                        if zx_rhbt_bytes > zx_rhbt_limit then
                            set zx_rhbt_failed to yes
                            set zx_rhbt_too_large to yes
                            set zx_rhbt_keep to no
                        else
                            set zx_rhbt_lines to push(zx_rhbt_lines, zx_rhbt_line)
                        end
                    end
                end
            end
        end
        if zx_rhbt_failed is yes then
            set zx_rhbt_result.too_large to zx_rhbt_too_large
            give back zx_rhbt_result
        end
        set zx_rhbt_result.ok to yes
        set zx_rhbt_result.text to text.join(zx_rhbt_lines, "\n")
        give back zx_rhbt_result
    end
    to zx_read_stream_bounded_text(zx_rsbt_path, zx_rsbt_limit)
        // Low-level bounded streaming read for proc metadata. Callers that
        // read untrusted filesystem paths must use zx_read_bounded_text so the
        // opened descriptor is post-open identity checked.
        set zx_rsbt_result to {ok: no, text: "", too_large: no}
        if not is_text(zx_rsbt_path) or zx_rsbt_path is "" then
            give back zx_rsbt_result
        end
        set zx_rsbt_valid to zx_valid_read_limit(zx_rsbt_limit)
        if zx_rsbt_valid is nothing then
            give back zx_rsbt_result
        end
        set zx_rsbt_limit to zx_rsbt_valid
        set zx_rsbt_handle to nothing
        try
            set zx_rsbt_handle to files.open_lines(zx_rsbt_path)
        catch zx_rsbt_open_problem
            set zx_rsbt_handle to nothing
        end
        if zx_rsbt_handle is nothing then
            give back zx_rsbt_result
        end
        set zx_rsbt_result to zx_read_handle_bounded_text(zx_rsbt_handle, zx_rsbt_limit)
        try
            files.close(zx_rsbt_handle)
        catch zx_rsbt_close_problem
        end
        give back zx_rsbt_result
    end
    to zx_read_bounded_text(zx_rbt_path, zx_rbt_limit)
        // Delegate to the descriptor-anchored bounded reader so the pre-open
        // lstat cannot be raced: the post-open pinned descriptor is verified
        // for identity, privacy, and hard size caps before streaming.
        if not is_text(zx_rbt_path) or zx_rbt_path is "" then
            give back ""
        end
        set zx_rbt_valid to zx_valid_read_limit(zx_rbt_limit)
        if zx_rbt_valid is nothing then
            give back ""
        end
        set zx_rbt_read to zx_read_anchored_regular(zx_rbt_path, zx_rbt_valid)
        if zx_rbt_read.ok is yes then
            give back zx_rbt_read.text
        end
        give back ""
    end
    to zx_read_proc_field(zx_rpf_path, zx_rpf_label)
        // Proc files are streamed through the low-level bounded reader; they
        // are kernel-generated and may report size 0 in lstat even when large.
        set zx_rpf_text to zx_read_self_proc_text(zx_rpf_path, 65536)
        if zx_byte_length(zx_rpf_text) > 65536 then
            give back ""
        end
        for each zx_rpf_line in text.split(zx_rpf_text, "\n")
            if text.starts_with(zx_rpf_line, zx_rpf_label + ":") or text.starts_with(zx_rpf_line, zx_rpf_label + "=") then
                give back zx_rpf_line
            end
        end
        give back zx_rpf_text
    end
    to zx_parse_proc_uid_text(zx_ppu_text)
        if not is_text(zx_ppu_text) or zx_byte_length(zx_ppu_text) > 65536 then
            give back ""
        end
        for each zx_ppu_line in text.split(zx_ppu_text, "\n")
            set zx_ppu_trimmed to text.trim(zx_ppu_line)
            if text.starts_with(zx_ppu_trimmed, "Uid:") then
                set zx_ppu_rest to text.trim(text.slice(zx_ppu_trimmed, 4, length(zx_ppu_trimmed) - 4))
                if zx_ppu_rest is "" then
                    give back ""
                end
                set zx_ppu_norm to text.replace(zx_ppu_rest, "\t", " ")
                set zx_ppu_fields to []
                for each zx_ppu_part in text.split(zx_ppu_norm, " ")
                    set zx_ppu_clean to text.trim(zx_ppu_part)
                    if zx_ppu_clean is not "" then
                        set zx_ppu_fields to push(zx_ppu_fields, zx_ppu_clean)
                    end
                end
                // Linux /proc/self/status Uid has exactly four integer fields.
                if length(zx_ppu_fields) is not 4 then
                    give back ""
                end
                for each zx_ppu_field in zx_ppu_fields
                    if length(zx_ppu_field) is 0 or length(zx_ppu_field) > 10 then
                        give back ""
                    end
                    set zx_ppu_i to 0
                    while zx_ppu_i < length(zx_ppu_field)
                        if text.index_of("0123456789", zx_char_at(zx_ppu_field, zx_ppu_i)) is nothing then
                            give back ""
                        end
                        set zx_ppu_i to zx_ppu_i + 1
                    end
                end
                set zx_ppu_num to zx_int_in_range(zx_ppu_fields[0], 0, 4294967295)
                if zx_ppu_num is nothing then
                    give back ""
                end
                give back to_text(zx_ppu_num)
            end
        end
        give back ""
    end
    to zx_current_uid()
        zx_test_provider_ensure()
        set zx_cu_test_provider to zx_test_os_provider_cache
        if is_record(zx_cu_test_provider) then
            if zx_cu_test_provider.uid_text is not "" then
                give back zx_cu_test_provider.uid_text
            end
        end
        set zx_cu_line to zx_read_proc_field("/proc/self/status", "Uid")
        set zx_cu_uid to zx_parse_proc_uid_text(zx_cu_line)
        if zx_cu_uid is "" then
            set zx_cu_thread to zx_read_proc_field("/proc/thread-self/status", "Uid")
            set zx_cu_uid to zx_parse_proc_uid_text(zx_cu_thread)
        end
        give back zx_cu_uid
    end
    to zx_stat_private_ok(zx_spo_stat, zx_spo_required)
        if zx_spo_required is no then
            give back yes
        end
        if not is_record(zx_spo_stat) then
            give back no
        end
        // Fail closed on partial metadata: only an explicit `is_symlink: no`
        // and exact `kind: "file"` are trusted. Missing, nothing, string, or
        // numeric is_symlink values must never be treated as regular files.
        if zx_get(zx_spo_stat, "is_symlink", nothing) is not no then
            give back no
        end
        if zx_get(zx_spo_stat, "kind", nothing) is not "file" then
            give back no
        end
        set zx_spo_mode to zx_get(zx_spo_stat, "mode", nothing)
        if is_number(zx_spo_mode) is no or zx_finite_number(zx_spo_mode) is no then
            give back no
        end
        // Require the complete low permission mask: setuid, setgid, and
        // sticky bits (0o4000, 0o2000, 0o1000) must also be absent. floor()
        // also rejects fractional modes.
        if zx_spo_mode < 0 or zx_spo_mode > 1000000000 or floor(zx_spo_mode) is not zx_spo_mode then
            give back no
        end
        if zx_spo_mode % 4096 is not 384 then
            give back no
        end
        set zx_spo_uid to zx_get(zx_spo_stat, "uid", nothing)
        if is_number(zx_spo_uid) is no or zx_finite_number(zx_spo_uid) is no then
            give back no
        end
        zx_test_provider_ensure()
        set zx_spo_provider to zx_test_os_provider_cache
        if is_record(zx_spo_provider) then
            if zx_spo_provider.uid_text is not "" then
                if to_text(floor(zx_spo_uid)) is not zx_spo_provider.uid_text or floor(zx_spo_uid) is not zx_spo_uid then
                    give back no
                end
                give back yes
            end
        end
        set zx_spo_my_uid to zx_int_value(zx_current_uid())
        set zx_spo_file_uid to zx_int_value(zx_spo_uid)
        if zx_spo_my_uid is nothing or zx_spo_file_uid is nothing then
            give back no
        end
        if zx_spo_my_uid is not zx_spo_file_uid then
            give back no
        end
        give back yes
    end
    to zx_stat_private_compatible(zx_spc_stat)
        // Strict metadata check: missing or partial mode/uid always fails
        // closed; lexical paths are never accepted as a substitute.
        give back zx_stat_private_ok(zx_spc_stat, yes)
    end
    to zx_directory_trusted_nonwritable(zx_dtn_stat)
        if not is_record(zx_dtn_stat) then
            give back no
        end
        // Require explicit non-symlink and exact directory metadata; partial
        // or wrong-typed is_symlink values fail closed.
        if zx_get(zx_dtn_stat, "is_symlink", nothing) is not no then
            give back no
        end
        if zx_get(zx_dtn_stat, "kind", nothing) is not "directory" then
            give back no
        end
        set zx_dtn_mode to zx_get(zx_dtn_stat, "mode", nothing)
        set zx_dtn_uid to zx_get(zx_dtn_stat, "uid", nothing)
        if is_number(zx_dtn_mode) is no or is_number(zx_dtn_uid) is no then
            give back no
        end
        if zx_finite_number(zx_dtn_mode) is no or zx_finite_number(zx_dtn_uid) is no then
            give back no
        end
        if zx_dtn_mode < 0 or zx_dtn_mode > 1000000000 or floor(zx_dtn_mode) is not zx_dtn_mode then
            give back no
        end
        if floor(zx_dtn_uid) is not zx_dtn_uid then
            give back no
        end
        zx_test_provider_ensure()
        set zx_dtn_provider to zx_test_os_provider_cache
        set zx_dtn_provider_active to no
        if is_record(zx_dtn_provider) then
            if zx_dtn_provider.uid_text is not "" then
                set zx_dtn_provider_active to yes
                if to_text(floor(zx_dtn_uid)) is not zx_dtn_provider.uid_text then
                    give back no
                end
            end
        end
        if zx_dtn_provider_active is no then
            set zx_dtn_my_uid to zx_int_value(zx_current_uid())
            set zx_dtn_dir_uid to zx_int_value(zx_dtn_uid)
            if zx_dtn_my_uid is nothing or zx_dtn_dir_uid is nothing or zx_dtn_my_uid is not zx_dtn_dir_uid then
                give back no
            end
        end
        // Reject special permission bits and group/other writable parents;
        // common 0755/0711 HOME modes are trusted because state files
        // themselves must be 0600.
        if floor(zx_dtn_mode / 512) % 8 > 0 then
            give back no
        end
        if floor(zx_dtn_mode / 16) % 2 > 0 then
            give back no
        end
        if floor(zx_dtn_mode / 2) % 2 > 0 then
            give back no
        end
        give back yes
    end
    to zx_directory_trusted_compatible(zx_dtc_stat)
        // Strict metadata check: missing or partial mode/uid fails closed.
        give back zx_directory_trusted_nonwritable(zx_dtc_stat)
    end
    to zx_path_under_root(zx_pur_path, zx_pur_root)
        if not is_text(zx_pur_path) or not is_text(zx_pur_root) then
            give back no
        end
        if zx_pur_path is "" or zx_pur_root is "" or zx_pur_root is "/" then
            give back no
        end
        if text.starts_with(zx_pur_path, "/") is no or text.starts_with(zx_pur_root, "/") is no then
            give back no
        end
        if text.contains(zx_pur_path, NUL_BYTE) or text.contains(zx_pur_root, NUL_BYTE) then
            give back no
        end
        // Lexical containment must be over canonical segment paths: reject
        // trailing separators, empty interior segments (//), and dot/dot-dot
        // segments without splitting every component into a list.
        if text.ends_with(zx_pur_path, "/") or text.ends_with(zx_pur_root, "/") then
            give back no
        end
        if text.contains(zx_pur_path, "//") or text.contains(zx_pur_root, "//") then
            give back no
        end
        if text.contains(zx_pur_path, "/./") or text.ends_with(zx_pur_path, "/.") then
            give back no
        end
        if text.contains(zx_pur_root, "/./") or text.ends_with(zx_pur_root, "/.") then
            give back no
        end
        if text.contains(zx_pur_path, "/../") or text.ends_with(zx_pur_path, "/..") then
            give back no
        end
        if text.contains(zx_pur_root, "/../") or text.ends_with(zx_pur_root, "/..") then
            give back no
        end
        if zx_pur_path is zx_pur_root then
            give back yes
        end
        if text.starts_with(zx_pur_path, zx_pur_root + "/") then
            give back yes
        end
        give back no
    end
    to zx_utf8_decode_bytes(zx_udb_bytes, zx_udb_start)
        if not is_list(zx_udb_bytes) or zx_udb_start < 0 or zx_udb_start >= length(zx_udb_bytes) then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "truncated UTF-8 sequence"}
        end
        set zx_udb_b0 to zx_int_in_range(zx_udb_bytes[zx_udb_start], 0, 255)
        if zx_udb_b0 is nothing then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 byte"}
        end
        if zx_udb_b0 < 128 then
            give back {ok: yes, cp: zx_udb_b0, next: zx_udb_start + 1, message: ""}
        end
        set zx_udb_need to 0
        if zx_udb_b0 >= 194 and zx_udb_b0 <= 223 then
            set zx_udb_need to 2
        else if zx_udb_b0 >= 224 and zx_udb_b0 <= 239 then
            set zx_udb_need to 3
        else if zx_udb_b0 >= 240 and zx_udb_b0 <= 244 then
            set zx_udb_need to 4
        else
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 leading byte"}
        end
        if zx_udb_start + zx_udb_need > length(zx_udb_bytes) then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "truncated UTF-8 sequence"}
        end
        set zx_udb_b1 to zx_int_in_range(zx_udb_bytes[zx_udb_start + 1], 0, 255)
        if zx_udb_b1 is nothing or zx_udb_b1 < 128 or zx_udb_b1 > 191 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 continuation byte"}
        end
        if zx_udb_need is 2 then
            set zx_udb_cp to (zx_udb_b0 - 192) * 64 + (zx_udb_b1 - 128)
            if zx_udb_cp < 128 then
                give back {ok: no, cp: -1, next: zx_udb_start, message: "overlong UTF-8 sequence"}
            end
            give back {ok: yes, cp: zx_udb_cp, next: zx_udb_start + 2, message: ""}
        end
        set zx_udb_b2 to zx_int_in_range(zx_udb_bytes[zx_udb_start + 2], 0, 255)
        if zx_udb_b2 is nothing or zx_udb_b2 < 128 or zx_udb_b2 > 191 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 continuation byte"}
        end
        if zx_udb_need is 3 then
            set zx_udb_cp to (zx_udb_b0 - 224) * 4096 + (zx_udb_b1 - 128) * 64 + (zx_udb_b2 - 128)
            if zx_udb_cp < 2048 then
                give back {ok: no, cp: -1, next: zx_udb_start, message: "overlong UTF-8 sequence"}
            end
            if zx_udb_cp >= 55296 and zx_udb_cp <= 57343 then
                give back {ok: no, cp: -1, next: zx_udb_start, message: "UTF-8 surrogate codepoint"}
            end
            give back {ok: yes, cp: zx_udb_cp, next: zx_udb_start + 3, message: ""}
        end
        set zx_udb_b3 to zx_int_in_range(zx_udb_bytes[zx_udb_start + 3], 0, 255)
        if zx_udb_b3 is nothing or zx_udb_b3 < 128 or zx_udb_b3 > 191 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "invalid UTF-8 continuation byte"}
        end
        set zx_udb_cp to (zx_udb_b0 - 240) * 262144 + (zx_udb_b1 - 128) * 4096 + (zx_udb_b2 - 128) * 64 + (zx_udb_b3 - 128)
        if zx_udb_cp < 65536 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "overlong UTF-8 sequence"}
        end
        if zx_udb_cp > 1114111 then
            give back {ok: no, cp: -1, next: zx_udb_start, message: "UTF-8 codepoint is out of range"}
        end
        give back {ok: yes, cp: zx_udb_cp, next: zx_udb_start + 4, message: ""}
    end
    to zx_utf8_cp_at(zx_ucp_text, zx_ucp_index)
        set zx_ucp_ch to zx_char_at(zx_ucp_text, zx_ucp_index)
        set zx_ucp_bytes to []
        try
            set zx_ucp_bytes to bytes.from_text(zx_ucp_ch)
        catch zx_ucp_problem
            give back -1
        end
        if length(zx_ucp_bytes) is 0 then
            give back -1
        end
        set zx_ucp_decoded to zx_utf8_decode_bytes(zx_ucp_bytes, 0)
        if zx_ucp_decoded.ok is no or zx_ucp_decoded.next is not length(zx_ucp_bytes) then
            give back -1
        end
        give back zx_ucp_decoded.cp
    end
    to zx_truncate_utf8_bytes(zx_tub_value, zx_tub_limit)
        // Reject NaN, infinities, fractions, strings, records, negatives, and
        // oversized limits before any comparison or arithmetic can be bypassed.
        set zx_tub_valid_limit to zx_valid_aggregate_limit(zx_tub_limit)
        if zx_tub_valid_limit is nothing then
            give back ""
        end
        set zx_tub_limit to zx_tub_valid_limit
        set zx_tub_text to zx_text_or(zx_tub_value, "")
        if not is_text(zx_tub_text) then
            give back ""
        end
        if zx_tub_limit <= 0 then
            give back ""
        end
        set zx_tub_bytes to []
        try
            set zx_tub_bytes to bytes.from_text(zx_tub_text)
        catch zx_tub_problem
            give back ""
        end
        if length(zx_tub_bytes) <= zx_tub_limit then
            give back zx_tub_text
        end
        set zx_tub_out to ""
        set zx_tub_used to 0
        set zx_tub_i to 0
        while zx_tub_i < length(zx_tub_text)
            set zx_tub_ch to zx_char_at(zx_tub_text, zx_tub_i)
            set zx_tub_ch_bytes to []
            try
                set zx_tub_ch_bytes to bytes.from_text(zx_tub_ch)
            catch zx_tub_ch_problem
                break
            end
            if zx_tub_used + length(zx_tub_ch_bytes) > zx_tub_limit then
                break
            end
            set zx_tub_out to zx_tub_out + zx_tub_ch
            set zx_tub_used to zx_tub_used + length(zx_tub_ch_bytes)
            set zx_tub_i to zx_tub_i + 1
        end
        give back zx_tub_out
    end
    to zx_text_has_control_mode(zx_thcm_value, zx_thcm_allow_lf_cr)
        if not is_text(zx_thcm_value) then
            give back yes
        end
        if zx_thcm_value is "" then
            give back no
        end
        // Fast combined precheck: one regex proves the common printable-ASCII
        // case is clean. Only strings containing non-ASCII or disallowed ASCII
        // controls proceed to a second check and the UTF-8 decoder below.
        try
            if zx_thcm_allow_lf_cr is yes then
                if regex.is_match(zx_thcm_value, "[^\\x0a\\x0d\\x20-\\x7e]") is no then
                    give back no
                end
                if regex.is_match(zx_thcm_value, "[\\x00-\\x09\\x0b\\x0c\\x0e-\\x1f\\x7f]") is yes then
                    give back yes
                end
            else
                if regex.is_match(zx_thcm_value, "[^\\x20-\\x7e]") is no then
                    give back no
                end
                if regex.is_match(zx_thcm_value, "[\\x00-\\x1f\\x7f]") is yes then
                    give back yes
                end
            end
        catch zx_thcm_regex_problem
        end
        set zx_thcm_bytes to []
        try
            set zx_thcm_bytes to bytes.from_text(zx_thcm_value)
        catch zx_thcm_problem
            give back yes
        end
        if not is_list(zx_thcm_bytes) then
            give back yes
        end
        set zx_thcm_len to length(zx_thcm_bytes)
        set zx_thcm_i to 0
        set zx_thcm_prev to -1
        set zx_thcm_in_tags to no
        while zx_thcm_i < zx_thcm_len
            set zx_thcm_b to zx_thcm_bytes[zx_thcm_i]
            if zx_thcm_b < 128 then
                if zx_thcm_b < 32 or zx_thcm_b is 127 then
                    if zx_thcm_allow_lf_cr is no or (zx_thcm_b is not 10 and zx_thcm_b is not 13) then
                        give back yes
                    end
                end
                set zx_thcm_in_tags to no
                set zx_thcm_prev to zx_thcm_b
                set zx_thcm_i to zx_thcm_i + 1
            else
                set zx_thcm_dec to zx_utf8_decode_bytes(zx_thcm_bytes, zx_thcm_i)
                if zx_thcm_dec.ok is no or zx_thcm_dec.next <= zx_thcm_i then
                    give back yes
                end
                set zx_thcm_cp to zx_thcm_dec.cp
                set zx_thcm_tag_ok to no
                // Emoji tag sequences (subdivision flags) are a valid
                // Extended_Pictographic + tag-spec + cancel-tag cluster.
                if zx_thcm_cp >= 917536 and zx_thcm_cp <= 917630 then
                    if zx_thcm_prev is 127988 or zx_thcm_in_tags is yes then
                        set zx_thcm_tag_ok to yes
                        set zx_thcm_in_tags to yes
                    end
                else if zx_thcm_cp is 917631 then
                    if zx_thcm_prev is 127988 or zx_thcm_in_tags is yes then
                        set zx_thcm_tag_ok to yes
                        set zx_thcm_in_tags to no
                    end
                else
                    set zx_thcm_in_tags to no
                end
                if zx_thcm_tag_ok is no then
                    if zx_cp_is_control(zx_thcm_cp) is yes then
                        if zx_thcm_allow_lf_cr is no or (zx_thcm_cp is not 10 and zx_thcm_cp is not 13) then
                            give back yes
                        end
                    end
                end
                set zx_thcm_prev to zx_thcm_cp
                set zx_thcm_i to zx_thcm_dec.next
            end
        end
        if zx_thcm_in_tags is yes then
            give back yes
        end
        give back no
    end
    to zx_text_has_path_control(zx_tpc_value)
        give back zx_text_has_control_mode(zx_tpc_value, no)
    end
    to zx_text_has_legacy_path_control(zx_tlc_value)
        give back zx_text_has_control_mode(zx_tlc_value, yes)
    end
    to zx_text_has_control(zx_thc_value)
        give back zx_text_has_control_mode(zx_thc_value, no)
    end
    to zx_utf8_codepoint(zx_uc_ch)
        if not is_text(zx_uc_ch) then
            give back -1
        end
        set zx_uc_bytes to []
        try
            set zx_uc_bytes to bytes.from_text(zx_uc_ch)
        catch zx_uc_problem
            give back -1
        end
        if length(zx_uc_bytes) is 0 then
            give back -1
        end
        set zx_uc_decoded to zx_utf8_decode_bytes(zx_uc_bytes, 0)
        if zx_uc_decoded.ok is no or zx_uc_decoded.next is not length(zx_uc_bytes) then
            give back -1
        end
        give back zx_uc_decoded.cp
    end
    to zx_contains_control_char(zx_ccc_text)
        if not is_text(zx_ccc_text) then
            give back yes
        end
        give back zx_text_has_control(zx_ccc_text)
    end
    to zx_terminal_safe(zx_ts_value)
        set zx_ts_text to zx_text_or(zx_ts_value, "")
        if zx_text_has_control(zx_ts_text) is no then
            give back zx_ts_text
        end
        set zx_ts_parts to []
        set zx_ts_i to 0
        while zx_ts_i < length(zx_ts_text)
            set zx_ts_cp to zx_utf8_cp_at(zx_ts_text, zx_ts_i)
            if zx_cp_is_control(zx_ts_cp) then
                if zx_ts_cp is 10 then
                    set zx_ts_parts to push(zx_ts_parts, "\\n")
                else if zx_ts_cp is 13 then
                    set zx_ts_parts to push(zx_ts_parts, "\\r")
                else if zx_ts_cp is 27 then
                    set zx_ts_parts to push(zx_ts_parts, "\\e")
                else
                    set zx_ts_parts to push(zx_ts_parts, "?")
                end
            else
                set zx_ts_parts to push(zx_ts_parts, zx_char_at(zx_ts_text, zx_ts_i))
            end
            set zx_ts_i to zx_ts_i + 1
        end
        give back text.join(zx_ts_parts, "")
    end
    to zx_sanitize_message(zx_sm_value)
        set zx_sm_text to zx_text_or(zx_sm_value, "")
        set zx_sm_text to zx_truncate_utf8_bytes(zx_sm_text, 4096)
        set zx_sm_safe to zx_terminal_safe(zx_sm_text)
        if zx_byte_length(zx_sm_safe) > 4096 then
            set zx_sm_safe to zx_truncate_utf8_bytes(zx_sm_safe, 4096)
        end
        give back zx_sm_safe
    end
    to zx_format_path_record(zx_fpr_path)
        // One path per line protocol: escape record separators and all
        // terminal/Unicode format controls so stored paths cannot inject lines.
        give back zx_terminal_safe(zx_text_or(zx_fpr_path, ""))
    end
    to zx_sanitize_output(zx_so_value)
        set zx_so_text to zx_text_or(zx_so_value, "")
        set zx_so_parts to []
        set zx_so_i to 0
        while zx_so_i < length(zx_so_text)
            set zx_so_ch to zx_char_at(zx_so_text, zx_so_i)
            set zx_so_cp to zx_utf8_cp_at(zx_so_text, zx_so_i)
            if zx_so_cp is 10 then
                set zx_so_parts to push(zx_so_parts, "\\n")
            else if zx_so_cp is 9 then
                set zx_so_parts to push(zx_so_parts, bytes.text([9]))
            else if zx_cp_is_control(zx_so_cp) then
                if zx_so_cp is 13 then
                    set zx_so_parts to push(zx_so_parts, "\\r")
                else if zx_so_cp is 27 then
                    set zx_so_parts to push(zx_so_parts, "\\e")
                else
                    set zx_so_parts to push(zx_so_parts, "?")
                end
            else
                set zx_so_parts to push(zx_so_parts, zx_so_ch)
            end
            set zx_so_i to zx_so_i + 1
        end
        give back text.join(zx_so_parts, "")
    end
    to zx_unique_token()
        give back to_text(floor(time.now().seconds)) + "-" + uuid.generate()
    end
    to zx_sanitize_token(zx_st_value)
        if not is_text(zx_st_value) then
            give back ""
        end
        if length(zx_st_value) is 0 or length(zx_st_value) > MAX_TOKEN_LENGTH then
            give back ""
        end
        if zx_st_value is "." or zx_st_value is ".." then
            give back ""
        end
        if text.contains(zx_st_value, "..") or text.contains(zx_st_value, "/") or text.contains(zx_st_value, BACKSLASH_TEXT) then
            give back ""
        end
        if text.contains(zx_st_value, NUL_BYTE) or zx_text_has_control(zx_st_value) then
            give back ""
        end
        if text.trim(zx_st_value) is not zx_st_value then
            give back ""
        end
        try
            if regex.is_match(zx_st_value, "^[A-Za-z0-9._-]+$") is no then
                give back ""
            end
        catch zx_st_problem
            give back ""
        end
        give back zx_st_value
    end
    to zx_effective_token(zx_et_value)
        set zx_et_token to zx_sanitize_token(zx_et_value)
        if zx_et_token is "" then
            set zx_et_token to zx_unique_token()
        end
        give back zx_et_token
    end
    to zx_os_list_has_text(zx_olht_list, zx_olht_value)
        if not is_list(zx_olht_list) or not is_text(zx_olht_value) then
            give back no
        end
        for each zx_olht_item in zx_olht_list
            if zx_olht_item is zx_olht_value then
                give back yes
            end
        end
        give back no
    end
    to zx_raw_path_exists(zx_rpe_path)
        if not is_text(zx_rpe_path) or zx_rpe_path is "" then
            give back no
        end
        try
            set zx_rpe_meta to path.lstat(zx_rpe_path)
            if is_record(zx_rpe_meta) then
                give back yes
            end
        catch zx_rpe_problem
        end
        give back no
    end
    to zx_self_proc_path(zx_spp_name)
        // Prefer linux /proc/self, then /proc/thread-self, so a process whose
        // self symlink is unavailable can still use its thread-self view.
        if not is_text(zx_spp_name) or zx_spp_name is "" or text.contains(zx_spp_name, "/") or zx_spp_name is "." or zx_spp_name is ".." then
            give back ""
        end
        for each zx_spp_base in ["/proc/self/", "/proc/thread-self/"]
            set zx_spp_cand to zx_spp_base + zx_spp_name
            if zx_raw_path_exists(zx_spp_cand) is yes then
                give back zx_spp_cand
            end
        end
        give back ""
    end
    to zx_fd_root()
        // Descriptor pinning needs a directory that exposes /proc/self/fd-style
        // descriptor links. Fall back to /proc/thread-self/fd and /dev/fd when
        // available; callers fail closed when no descriptor view exists.
        try
            set zx_fdr_cached to zx_fdr_cache
            if is_text(zx_fdr_cached) and zx_fdr_cached is not "" then
                give back zx_fdr_cached
            end
        catch zx_fdr_cache_problem
        end
        for each zx_fdr_cand in ["/proc/self/fd", "/proc/thread-self/fd", "/dev/fd"]
            if zx_raw_path_exists(zx_fdr_cand) is yes then
                set zx_fdr_cache to zx_fdr_cand
                give back zx_fdr_cand
            end
        end
        give back ""
    end
    to zx_fd_entry_path(zx_fep_name)
        set zx_fep_root to zx_fd_root()
        if zx_fep_root is "" or not is_text(zx_fep_name) or zx_fep_name is "" then
            give back ""
        end
        give back zx_fep_root + "/" + zx_fep_name
    end
    to zx_fdinfo_path_for(zx_fdip_name)
        if not is_text(zx_fdip_name) or zx_fdip_name is "" then
            give back ""
        end
        set zx_fdip_root to zx_fd_root()
        if text.starts_with(zx_fdip_root, "/proc/thread-self/fd") then
            set zx_fdip_cand to "/proc/thread-self/fdinfo/" + zx_fdip_name
            if zx_raw_path_exists(zx_fdip_cand) is yes then
                give back zx_fdip_cand
            end
            return ""
        end
        set zx_fdip_cand to "/proc/self/fdinfo/" + zx_fdip_name
        if zx_raw_path_exists(zx_fdip_cand) is yes then
            give back zx_fdip_cand
        end
        set zx_fdip_thread to "/proc/thread-self/fdinfo/" + zx_fdip_name
        if zx_raw_path_exists(zx_fdip_thread) is yes then
            give back zx_fdip_thread
        end
        give back ""
    end
    to zx_read_self_proc_text(zx_rsp_path, zx_rsp_limit)
        if not is_text(zx_rsp_path) or zx_rsp_path is "" then
            give back ""
        end
        set zx_rsp_valid to zx_valid_read_limit(zx_rsp_limit)
        if zx_rsp_valid is nothing then
            give back ""
        end
        set zx_rsp_limit to zx_rsp_valid
        set zx_rsp_result to zx_read_stream_bounded_text(zx_rsp_path, zx_rsp_limit)
        if zx_rsp_result.ok is no then
            give back ""
        end
        if not is_text(zx_rsp_result.text) or zx_byte_length(zx_rsp_result.text) > zx_rsp_limit then
            give back ""
        end
        give back zx_rsp_result.text
    end
    to zx_fdinfo_read_text(zx_fdrt_fd_path)
        set zx_fdrt_root to zx_fd_root()
        if not is_text(zx_fdrt_fd_path) or zx_fdrt_root is "" or text.starts_with(zx_fdrt_fd_path, zx_fdrt_root + "/") is no then
            give back ""
        end
        set zx_fdrt_name to text.slice(zx_fdrt_fd_path, length(zx_fdrt_root) + 1, length(zx_fdrt_fd_path) - length(zx_fdrt_root) - 1)
        if zx_fdrt_name is "" or zx_strict_decimal_integer_text(zx_fdrt_name) is no or zx_text_has_control(zx_fdrt_name) or text.contains(zx_fdrt_name, "/") then
            give back ""
        end
        set zx_fdrt_info_path to zx_fdinfo_path_for(zx_fdrt_name)
        if zx_fdrt_info_path is "" then
            give back ""
        end
        set zx_fdrt_text to ""
        try
            set zx_fdrt_text to files.read(zx_fdrt_info_path)
        catch zx_fdrt_read_problem
            give back ""
        end
        if not is_text(zx_fdrt_text) or zx_byte_length(zx_fdrt_text) > 4096 then
            give back ""
        end
        give back zx_fdrt_text
    end
    to zx_fdinfo_field(zx_fdf_fd_path, zx_fdf_prefix)
        set zx_fdf_text to zx_fdinfo_read_text(zx_fdf_fd_path)
        if zx_fdf_text is "" then
            give back ""
        end
        for each zx_fdf_line in text.split(zx_fdf_text, "\n")
            if text.starts_with(zx_fdf_line, zx_fdf_prefix) then
                set zx_fdf_rest to text.trim(text.slice(zx_fdf_line, length(zx_fdf_prefix), length(zx_fdf_line) - length(zx_fdf_prefix)))
                if zx_fdf_rest is not "" and zx_strict_decimal_integer_text(zx_fdf_rest) is yes then
                    give back zx_fdf_rest
                end
            end
        end
        give back ""
    end
    to zx_fdinfo_identity(zx_fdii_fd_path)
        set zx_fdii_out to {ino: "", dev: ""}
        set zx_fdii_text to zx_fdinfo_read_text(zx_fdii_fd_path)
        if zx_fdii_text is "" then
            give back zx_fdii_out
        end
        set zx_fdii_mnt to ""
        for each zx_fdii_line in text.split(zx_fdii_text, "\n")
            if text.starts_with(zx_fdii_line, "ino:") then
                set zx_fdii_val to text.trim(text.slice(zx_fdii_line, 4, length(zx_fdii_line) - 4))
                if zx_fdii_val is not "" and zx_strict_decimal_integer_text(zx_fdii_val) is yes then
                    set zx_fdii_out.ino to zx_fdii_val
                end
            else if text.starts_with(zx_fdii_line, "dev:") then
                set zx_fdii_val to text.trim(text.slice(zx_fdii_line, 4, length(zx_fdii_line) - 4))
                if zx_fdii_val is not "" and zx_strict_decimal_integer_text(zx_fdii_val) is yes then
                    set zx_fdii_out.dev to zx_fdii_val
                end
            else if text.starts_with(zx_fdii_line, "mnt_id:") then
                set zx_fdii_val to text.trim(text.slice(zx_fdii_line, 7, length(zx_fdii_line) - 7))
                if zx_fdii_val is not "" and zx_strict_decimal_integer_text(zx_fdii_val) is yes then
                    set zx_fdii_mnt to zx_fdii_val
                end
            end
        end
        if zx_fdii_out.dev is "" then
            set zx_fdii_out.dev to zx_fdii_mnt
        end
        give back zx_fdii_out
    end
    to zx_real_path_identity(zx_rpi_path)
        set zx_rpi_out to {ino: "", dev: ""}
        if not is_text(zx_rpi_path) or zx_rpi_path is "" then
            give back zx_rpi_out
        end
        set zx_rpi_root to zx_fd_root()
        if zx_rpi_root is "" then
            give back zx_rpi_out
        end
        set zx_rpi_pre to zx_lstat_basic(zx_rpi_path)
        set zx_rpi_pre_ino to nothing
        set zx_rpi_pre_dev to nothing
        if is_record(zx_rpi_pre) then
            set zx_rpi_pre_ino to zx_get(zx_rpi_pre, "ino", zx_get(zx_rpi_pre, "inode", nothing))
            set zx_rpi_pre_dev to zx_get(zx_rpi_pre, "dev", zx_get(zx_rpi_pre, "device", nothing))
        end
        set zx_rpi_target to zx_lexical_abs(zx_rpi_path)
        if zx_rpi_target is "" then
            set zx_rpi_target to zx_rpi_path
        end
        try
            set zx_rpi_real to to_text(path.realpath(zx_rpi_path))
            if zx_rpi_real is not "" then
                set zx_rpi_target to zx_rpi_real
            end
        catch zx_rpi_real_problem
        end
        // Only descriptors whose link resolves to the exact path are
        // relevant; raw path.list snapshots include the listing descriptor
        // itself and can collide with its reused descriptor number.
        set zx_rpi_before to zx_fd_names_for_path(zx_rpi_path)
        if zx_rpi_before is nothing then
            give back zx_rpi_out
        end
        set zx_rpi_handle to nothing
        try
            set zx_rpi_handle to files.open_lines(zx_rpi_path)
        catch zx_rpi_open_problem
            set zx_rpi_handle to nothing
        end
        if zx_rpi_handle is nothing then
            give back zx_rpi_out
        end
        set zx_rpi_after to zx_fd_names_for_path(zx_rpi_path)
        if zx_rpi_after is nothing then
            try
                files.close(zx_rpi_handle)
            catch zx_rpi_close_problem
            end
            give back zx_rpi_out
        end
        set zx_rpi_new to zx_fd_new_names(zx_rpi_before, zx_rpi_after)
        if zx_rpi_new is nothing then
            try
                files.close(zx_rpi_handle)
            catch zx_rpi_close_problem
            end
            give back zx_rpi_out
        end
        set zx_rpi_matches to 0
        set zx_rpi_ino to ""
        set zx_rpi_dev to ""
        for each zx_rpi_cand in zx_rpi_new
            set zx_rpi_cand_path to zx_rpi_root + "/" + to_text(zx_rpi_cand)
            set zx_rpi_cand_ident to zx_fdinfo_identity(zx_rpi_cand_path)
            set zx_rpi_cand_ino to zx_rpi_cand_ident.ino
            set zx_rpi_cand_dev to zx_rpi_cand_ident.dev
            if zx_rpi_cand_ino is not "" and zx_strict_decimal_integer_text(zx_rpi_cand_ino) is yes then
                set zx_rpi_ident_ok to yes
                if zx_rpi_pre_ino is not nothing and to_text(zx_rpi_pre_ino) is not zx_rpi_cand_ino then
                    set zx_rpi_ident_ok to no
                end
                if zx_rpi_pre_dev is not nothing and zx_rpi_cand_dev is not "" and to_text(zx_rpi_pre_dev) is not zx_rpi_cand_dev then
                    set zx_rpi_ident_ok to no
                end
                if zx_rpi_ident_ok is yes then
                    set zx_rpi_matches to zx_rpi_matches + 1
                    if zx_rpi_ino is "" then
                        set zx_rpi_ino to zx_rpi_cand_ino
                        set zx_rpi_dev to zx_rpi_cand_dev
                    end
                end
            end
        end
        try
            files.close(zx_rpi_handle)
        catch zx_rpi_close_problem
        end
        if zx_rpi_matches is not 1 or zx_rpi_ino is "" then
            give back zx_rpi_out
        end
        set zx_rpi_out.ino to zx_rpi_ino
        set zx_rpi_out.dev to zx_rpi_dev
        give back zx_rpi_out
    end
    to zx_provider_override_value(zx_pov_values, zx_pov_path)
        if not is_record(zx_pov_values) then
            give back nothing
        end
        set zx_pov_keys to keys(zx_pov_values)
        if length(zx_pov_keys) is 0 then
            give back nothing
        end
        set zx_pov_is_collection to no
        if length(zx_pov_keys) is 2 then
            set zx_pov_has_entries to no
            set zx_pov_has_factory to no
            for each zx_pov_key in zx_pov_keys
                if zx_pov_key is "entries" then
                    set zx_pov_has_entries to yes
                end
                if zx_pov_key is "factory" then
                    set zx_pov_has_factory to yes
                end
            end
            if zx_pov_has_entries is yes and zx_pov_has_factory is yes then
                set zx_pov_is_collection to yes
            end
        end
        if zx_pov_is_collection is yes then
            try
                set zx_pov_got to collections.get(zx_pov_values, zx_pov_path)
                if is_record(zx_pov_got) then
                    give back zx_pov_got.value
                end
            catch zx_pov_get_problem
                give back nothing
            end
            give back nothing
        end
        give back zx_get(zx_pov_values, zx_pov_path, nothing)
    end
    to zx_provider_identity(zx_pid_path, zx_pid_stat, zx_pid_derive)
        set zx_pid_out to {ino: nothing, inode: nothing, dev: nothing, device: nothing}
        set zx_pid_need_ino to yes
        set zx_pid_need_dev to yes
        if is_record(zx_pid_stat) then
            // Raw lstat records expose only kind/size/is_symlink; injected
            // metadata records additionally carry the identity fields.
            if length(keys(zx_pid_stat)) >= 5 then
                set zx_pid_ino to zx_pid_stat.ino
                if zx_pid_ino is not nothing then
                    set zx_pid_out.ino to zx_pid_ino
                    set zx_pid_out.inode to zx_pid_ino
                    set zx_pid_need_ino to no
                end
                set zx_pid_dev to zx_pid_stat.dev
                if zx_pid_dev is not nothing then
                    set zx_pid_out.dev to zx_pid_dev
                    set zx_pid_out.device to zx_pid_dev
                    set zx_pid_need_dev to no
                end
            end
        end
        if zx_pid_derive is yes and (zx_pid_need_ino is yes or zx_pid_need_dev is yes) then
            set zx_pid_real to zx_real_path_identity(zx_pid_path)
            set zx_pid_real_ino to zx_pid_real.ino
            if zx_pid_need_ino is yes and zx_pid_real_ino is not "" then
                set zx_pid_out.ino to zx_pid_real_ino
                set zx_pid_out.inode to zx_pid_real_ino
            end
            set zx_pid_real_dev to zx_pid_real.dev
            if zx_pid_need_dev is yes and zx_pid_real_dev is not "" then
                set zx_pid_out.dev to zx_pid_real_dev
                set zx_pid_out.device to zx_pid_real_dev
            end
        end
        zx_test_provider_ensure()
        set zx_pid_provider to zx_test_os_provider_cache
        if is_record(zx_pid_provider) then
            if zx_pid_provider.inodes_active is yes then
                set zx_pid_ov_ino to zx_provider_override_value(zx_pid_provider.inodes, zx_pid_path)
                if zx_pid_ov_ino is not nothing then
                    set zx_pid_out.ino to zx_pid_ov_ino
                    set zx_pid_out.inode to zx_pid_ov_ino
                end
            end
            if zx_pid_provider.devs_active is yes then
                set zx_pid_ov_dev to zx_provider_override_value(zx_pid_provider.devs, zx_pid_path)
                if zx_pid_ov_dev is not nothing then
                    set zx_pid_out.dev to zx_pid_ov_dev
                    set zx_pid_out.device to zx_pid_ov_dev
                end
            end
        end
        give back zx_pid_out
    end
    to zx_os_provider_apply_metadata_core(zx_opam_path, zx_opam_stat, zx_opam_derive_ok)
        zx_test_provider_ensure()
        set zx_opam_provider to zx_test_os_provider_cache
        if not is_record(zx_opam_provider) then
            give back zx_opam_stat
        end
        if length(zx_opam_provider.symlinks) > 0 and zx_os_list_has_text(zx_opam_provider.symlinks, zx_opam_path) is yes then
            set zx_opam_sident to zx_provider_identity(zx_opam_path, zx_opam_stat, no)
            give back {kind: "symlink", is_symlink: yes, size: 0, ino: zx_opam_sident.ino, inode: zx_opam_sident.inode, dev: zx_opam_sident.dev, device: zx_opam_sident.device}
        end
        set zx_opam_uid to zx_opam_provider.uid
        if length(zx_opam_provider.directories) > 0 and zx_os_list_has_text(zx_opam_provider.directories, zx_opam_path) is yes then
            set zx_opam_dmode to zx_opam_provider.dir_mode
            if length(zx_opam_provider.writable_directories) > 0 and zx_os_list_has_text(zx_opam_provider.writable_directories, zx_opam_path) is yes then
                set zx_opam_dmode to 511
            end
            if zx_opam_uid is not nothing and is_number(zx_opam_dmode) then
                set zx_opam_dident to zx_provider_identity(zx_opam_path, zx_opam_stat, no)
                give back {kind: "directory", is_symlink: no, size: 0, mode: zx_opam_dmode, uid: zx_opam_uid, ino: zx_opam_dident.ino, inode: zx_opam_dident.inode, dev: zx_opam_dident.dev, device: zx_opam_dident.device}
            end
        end
        if not is_record(zx_opam_stat) then
            give back zx_opam_stat
        end
        if zx_opam_stat.kind is "symlink" or zx_opam_stat.is_symlink is yes then
            give back zx_opam_stat
        end
        set zx_opam_root to zx_opam_provider.root
        if not is_text(zx_opam_root) or zx_opam_root is "" then
            give back zx_opam_stat
        end
        if zx_opam_path is not zx_opam_root and text.starts_with(zx_opam_path, zx_opam_root + "/") is no then
            give back zx_opam_stat
        end
        set zx_opam_kind to zx_opam_stat.kind
        set zx_opam_mode to nothing
        if zx_opam_kind is "file" then
            set zx_opam_mode to zx_opam_provider.file_mode
        else if zx_opam_kind is "directory" then
            set zx_opam_mode to zx_opam_provider.dir_mode
        else
            give back zx_opam_stat
        end
        if zx_opam_mode is nothing or zx_opam_uid is nothing then
            give back zx_opam_stat
        end
        set zx_opam_derive to no
        if zx_opam_derive_ok is yes and zx_opam_kind is "file" then
            set zx_opam_derive to yes
        end
        if zx_opam_derive is no and zx_opam_provider.inodes_active is no and zx_opam_provider.devs_active is no then
            give back {kind: zx_opam_kind, is_symlink: zx_opam_stat.is_symlink, size: zx_opam_stat.size, mode: zx_opam_mode, uid: zx_opam_uid, ino: nothing, inode: nothing, dev: nothing, device: nothing}
        end
        set zx_opam_ident to zx_provider_identity(zx_opam_path, zx_opam_stat, zx_opam_derive)
        give back {kind: zx_opam_kind, is_symlink: zx_opam_stat.is_symlink, size: zx_opam_stat.size, mode: zx_opam_mode, uid: zx_opam_uid, ino: zx_opam_ident.ino, inode: zx_opam_ident.inode, dev: zx_opam_ident.dev, device: zx_opam_ident.device}
    end
    to zx_os_provider_apply_metadata(zx_opam_path, zx_opam_stat)
        give back zx_os_provider_apply_metadata_core(zx_opam_path, zx_opam_stat, yes)
    end
    to zx_lstat_safe(zx_ls_path)
        if not is_text(zx_ls_path) or zx_ls_path is "" then
            give back nothing
        end
        set zx_ls_stat to nothing
        try
            set zx_ls_maybe to path.lstat(zx_ls_path)
            if is_record(zx_ls_maybe) then
                set zx_ls_stat to zx_ls_maybe
            end
        catch zx_ls_problem
            set zx_ls_stat to nothing
        end
        give back zx_os_provider_apply_metadata(zx_ls_path, zx_ls_stat)
    end
    to zx_lstat_basic(zx_lsb_path)
        if not is_text(zx_lsb_path) or zx_lsb_path is "" then
            give back nothing
        end
        set zx_lsb_stat to nothing
        try
            set zx_lsb_maybe to path.lstat(zx_lsb_path)
            if is_record(zx_lsb_maybe) then
                set zx_lsb_stat to zx_lsb_maybe
            end
        catch zx_lsb_problem
            set zx_lsb_stat to nothing
        end
        give back zx_os_provider_apply_metadata_core(zx_lsb_path, zx_lsb_stat, no)
    end
    to zx_regular_file_status(zx_rf_path)
        set zx_rf_stat to zx_lstat_safe(zx_rf_path)
        if zx_rf_stat is nothing then
            give back {exists: no, ok: yes, message: ""}
        end
        if zx_get(zx_rf_stat, "is_symlink", no) is yes or zx_get(zx_rf_stat, "kind", "") is "symlink" then
            give back {exists: yes, ok: no, message: "path cannot be a symlink"}
        end
        if zx_get(zx_rf_stat, "kind", "") is not "file" then
            give back {exists: yes, ok: no, message: "path is not a regular file"}
        end
        give back {exists: yes, ok: yes, stat: zx_rf_stat, message: ""}
    end
    to zx_regular_file_status_basic(zx_rfb_path)
        set zx_rfb_stat to zx_lstat_basic(zx_rfb_path)
        if zx_rfb_stat is nothing then
            give back {exists: no, ok: yes, message: ""}
        end
        if zx_get(zx_rfb_stat, "is_symlink", no) is yes or zx_get(zx_rfb_stat, "kind", "") is "symlink" then
            give back {exists: yes, ok: no, message: "path cannot be a symlink"}
        end
        if zx_get(zx_rfb_stat, "kind", "") is not "file" then
            give back {exists: yes, ok: no, message: "path is not a regular file"}
        end
        give back {exists: yes, ok: yes, stat: zx_rfb_stat, message: ""}
    end
    to zx_canonical_path(zx_cp_value)
        if not is_text(zx_cp_value) or zx_cp_value is "" then
            give back ""
        end
        if text.contains(zx_cp_value, NUL_BYTE) then
            give back ""
        end
        set zx_cp_abs to ""
        try
            set zx_cp_abs to to_text(path.resolve(zx_cp_value))
        catch zx_cp_problem
            give back ""
        end
        if zx_cp_abs is "" then
            give back ""
        end
        set zx_cp_probe to zx_cp_abs
        set zx_cp_suffix to ""
        set zx_cp_guard to 0
        set zx_cp_found to no
        while zx_cp_guard < 64
            if zx_lstat_basic(zx_cp_probe) is not nothing then
                set zx_cp_found to yes
                break
            end
            set zx_cp_parent_raw to path.parent(zx_cp_probe)
            if zx_cp_parent_raw is nothing then
                break
            end
            set zx_cp_parent to to_text(zx_cp_parent_raw)
            if zx_cp_parent is "" or zx_cp_parent is zx_cp_probe then
                break
            end
            set zx_cp_name_raw to path.filename(zx_cp_probe)
            set zx_cp_name to ""
            if zx_cp_name_raw is not nothing then
                set zx_cp_name to to_text(zx_cp_name_raw)
            end
            if zx_cp_suffix is "" then
                set zx_cp_suffix to "/" + zx_cp_name
            else
                set zx_cp_suffix to "/" + zx_cp_name + zx_cp_suffix
            end
            set zx_cp_probe to zx_cp_parent
            set zx_cp_guard to zx_cp_guard + 1
        end
        // Reject over-deep or unresolvable paths instead of returning an
        // unverified lexical path that could bypass sensitive-root checks.
        if zx_cp_found is no then
            give back ""
        end
        set zx_cp_resolved to zx_cp_abs
        if zx_cp_found is yes then
            set zx_cp_real to ""
            try
                set zx_cp_real to to_text(path.realpath(zx_cp_probe))
            catch zx_cp_real_problem
                set zx_cp_real to ""
            end
            if zx_cp_real is not "" then
                if zx_cp_suffix is "" then
                    set zx_cp_resolved to zx_cp_real
                else if zx_cp_real is "/" then
                    set zx_cp_resolved to zx_cp_suffix
                else
                    set zx_cp_resolved to zx_cp_real + zx_cp_suffix
                end
            end
        end
        give back zx_cp_resolved
    end
    to zx_lexical_abs(zx_la_value)
        if not is_text(zx_la_value) or zx_la_value is "" then
            give back ""
        end
        if text.contains(zx_la_value, NUL_BYTE) then
            give back ""
        end
        set zx_la_abs to ""
        try
            set zx_la_abs to to_text(path.resolve(zx_la_value))
        catch zx_la_problem
            give back ""
        end
        if zx_la_abs is "" or text.starts_with(zx_la_abs, "/") is no then
            give back ""
        end
        give back zx_la_abs
    end
    to zx_parent_is_directory(zx_pd_path)
        set zx_pd_raw to path.parent(zx_pd_path)
        if zx_pd_raw is nothing then
            give back no
        end
        set zx_pd_parent to to_text(zx_pd_raw)
        if zx_pd_parent is "" or zx_pd_parent is zx_pd_path then
            give back no
        end
        set zx_pd_stat to zx_lstat_basic(zx_pd_parent)
        if zx_pd_stat is nothing then
            give back no
        end
        if zx_get(zx_pd_stat, "is_symlink", no) is yes or zx_get(zx_pd_stat, "kind", "") is "symlink" then
            give back no
        end
        if zx_get(zx_pd_stat, "kind", "") is "directory" then
            give back yes
        end
        give back no
    end
    to zx_path_has_symlink_component(zx_psc_path)
        if not is_text(zx_psc_path) or zx_psc_path is "" then
            give back yes
        end
        set zx_psc_abs to zx_lexical_abs(zx_psc_path)
        if zx_psc_abs is "" then
            give back yes
        end
        set zx_psc_prefix to ""
        for each zx_psc_part in text.split(zx_psc_abs, "/")
            if zx_psc_part is not "" then
                set zx_psc_prefix to zx_psc_prefix + "/" + zx_psc_part
                set zx_psc_meta to zx_lstat_basic(zx_psc_prefix)
                if zx_psc_meta is not nothing then
                    if zx_get(zx_psc_meta, "is_symlink", no) is yes or zx_get(zx_psc_meta, "kind", "") is "symlink" then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to zx_sensitive_path(zx_sp_value)
        if not is_text(zx_sp_value) then
            give back yes
        end
        if zx_sp_value is "" or text.trim(zx_sp_value) is "" then
            give back yes
        end
        if text.contains(zx_sp_value, NUL_BYTE) then
            give back yes
        end
        if zx_text_has_control(zx_sp_value) then
            give back yes
        end
        if zx_byte_length(zx_sp_value) > MAX_PATH_LENGTH then
            give back yes
        end
        set zx_sp_canon to zx_canonical_path(zx_sp_value)
        if zx_sp_canon is "" then
            give back yes
        end
        for each zx_sp_prefix in ["/dev", "/proc", "/sys"]
            if zx_sp_canon is zx_sp_prefix or text.starts_with(zx_sp_canon, zx_sp_prefix + "/") then
                give back yes
            end
        end
        give back no
    end
    to zx_resolve_target_path(zx_rt_value)
        if not is_text(zx_rt_value) or zx_rt_value is "" then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path must be non-empty text"}
        end
        if text.contains(zx_rt_value, NUL_BYTE) then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path contains a NUL byte"}
        end
        if zx_text_has_control(zx_rt_value) then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path contains terminal control characters"}
        end
        if zx_byte_length(zx_rt_value) > MAX_PATH_LENGTH then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path is too long"}
        end
        set zx_rt_lex to zx_lexical_abs(zx_rt_value)
        if zx_rt_lex is "" then
            give back {ok: no, path: "", exists: no, stat: nothing, message: "path is invalid"}
        end
        if zx_sensitive_path(zx_rt_lex) is yes then
            give back {ok: no, path: zx_rt_lex, exists: no, stat: nothing, message: "path cannot be a device or virtual file"}
        end
        // Walk each ancestor once. The leaf is inspected with the metadata
        // lstat below, so reject symlink ancestors here and reuse the parent
        // stat if the target does not exist yet.
        set zx_rt_prefix to ""
        set zx_rt_parts to text.split(zx_rt_lex, "/")
        set zx_rt_n to length(zx_rt_parts)
        set zx_rt_i to 0
        set zx_rt_parent_stat to nothing
        set zx_rt_parent_path to ""
        while zx_rt_i < zx_rt_n
            set zx_rt_part to zx_rt_parts[zx_rt_i]
            if zx_rt_part is not "" then
                set zx_rt_prefix to zx_rt_prefix + "/" + zx_rt_part
                if zx_rt_i < zx_rt_n - 1 then
                    set zx_rt_meta to zx_lstat_basic(zx_rt_prefix)
                    if zx_rt_meta is not nothing then
                        if zx_rt_meta.is_symlink is yes or zx_rt_meta.kind is "symlink" then
                            give back {ok: no, path: zx_rt_lex, exists: no, stat: nothing, message: "path cannot contain symlink components"}
                        end
                    end
                    set zx_rt_parent_path to zx_rt_prefix
                    set zx_rt_parent_stat to zx_rt_meta
                end
            end
            set zx_rt_i to zx_rt_i + 1
        end
        // With no symlink components, the lexical absolute path equals the
        // canonical path; still verify the leaf itself is not a symlink.
        set zx_rt_canon to zx_rt_lex
        set zx_rt_stat to zx_lstat_safe(zx_rt_canon)
        if zx_rt_stat is not nothing then
            if zx_get(zx_rt_stat, "is_symlink", no) is yes or zx_get(zx_rt_stat, "kind", "") is "symlink" then
                set zx_rt_leaf_meta to zx_lstat_basic(zx_rt_canon)
                if zx_get(zx_rt_leaf_meta, "kind", "") is "file" then
                    // Content lstat should always agree; a metadata-less or
                    // partial record fails closed as unsafe.
                    give back {ok: no, path: zx_rt_canon, exists: yes, stat: zx_rt_stat, message: "path cannot be a symlink"}
                end
                give back {ok: no, path: zx_rt_canon, exists: yes, stat: zx_rt_stat, message: "path cannot be a symlink"}
            end
            if zx_get(zx_rt_stat, "kind", "") is not "file" then
                give back {ok: no, path: zx_rt_canon, exists: yes, stat: zx_rt_stat, message: "path is not a regular file"}
            end
            give back {ok: yes, path: zx_rt_canon, exists: yes, stat: zx_rt_stat, message: ""}
        end
        // For a not-yet-existing target, require an existing real parent.
        if zx_rt_parent_path is "" or zx_rt_parent_path is zx_rt_canon then
            give back {ok: no, path: zx_rt_canon, exists: no, stat: nothing, message: "parent directory is missing"}
        end
        set zx_rt_pstat to zx_rt_parent_stat
        if zx_rt_pstat is nothing or zx_get(zx_rt_pstat, "kind", "") is not "directory" or zx_get(zx_rt_pstat, "is_symlink", no) is yes then
            give back {ok: no, path: zx_rt_canon, exists: no, stat: nothing, message: "parent directory is missing or invalid"}
        end
        give back {ok: yes, path: zx_rt_canon, exists: no, stat: nothing, message: ""}
    end
    to zx_current_pid()
        set zx_cp_test_provider to zx_test_os_provider_get()
        if is_record(zx_cp_test_provider) then
            set zx_cp_provider to zx_int_in_range(zx_get(zx_cp_test_provider, "current_pid", nothing), 1, MAX_SAFE_INTEGER)
            if zx_cp_provider is not nothing then
                give back zx_cp_provider
            end
            give back 0
        end
        set zx_cp_pid to 0
        try
            set zx_cp_stat_path to zx_self_proc_path("stat")
            if zx_cp_stat_path is "" then
                set zx_cp_stat_path to "/proc/self/stat"
            end
            set zx_cp_text to zx_read_self_proc_text(zx_cp_stat_path, 65536)
            set zx_cp_space to text.index_of(zx_cp_text, " ")
            if zx_cp_space is not nothing then
                set zx_cp_pid to zx_int_or(text.slice(zx_cp_text, 0, zx_cp_space), 0)
            end
        catch zx_cp_problem
            set zx_cp_pid to 0
        end
        if zx_cp_pid <= 0 then
            // Never impersonate PID 1 or any live process: fail closed so the
            // caller refuses to build a lock/claim payload.
            give back 0
        end
        give back zx_cp_pid
    end
    to zx_os_provider_pid_entry(zx_oppe_pid)
        set zx_oppe_provider to zx_test_os_provider_get()
        if not is_record(zx_oppe_provider) then
            give back nothing
        end
        set zx_oppe_pids to zx_get(zx_oppe_provider, "pids", {})
        if is_record(zx_oppe_pids) then
            for each zx_oppe_key in keys(zx_oppe_pids)
                if zx_oppe_key is to_text(zx_oppe_pid) then
                    set zx_oppe_value to zx_get(zx_oppe_pids, zx_oppe_key, nothing)
                    if is_record(zx_oppe_value) then
                        give back zx_oppe_value
                    end
                end
            end
        end
        set zx_oppe_current to zx_int_in_range(zx_get(zx_oppe_provider, "current_pid", nothing), 1, MAX_SAFE_INTEGER)
        if zx_oppe_current is not nothing and zx_oppe_current is zx_oppe_pid then
            give back {alive: yes, started: zx_get(zx_oppe_provider, "current_start", nothing)}
        end
        give back {alive: no, started: nothing}
    end
    to zx_proc_start_time(zx_pst_pid)
        set zx_pst_num to zx_int_in_range(zx_pst_pid, 1, MAX_SAFE_INTEGER)
        if zx_pst_num is nothing then
            give back nothing
        end
        if is_record(zx_test_os_provider_get()) then
            set zx_pst_entry to zx_os_provider_pid_entry(zx_pst_num)
            if not is_record(zx_pst_entry) or zx_get(zx_pst_entry, "alive", no) is no then
                give back nothing
            end
            give back zx_int_in_range(zx_get(zx_pst_entry, "started", nothing), 0, MAX_SAFE_INTEGER)
        end
        set zx_pst_text to ""
        try
            set zx_pst_text to zx_read_self_proc_text("/proc/" + to_text(zx_pst_num) + "/stat", 65536)
        catch zx_pst_problem
            give back nothing
        end
        if zx_byte_length(zx_pst_text) > 65536 then
            give back nothing
        end
        set zx_pst_last to -1
        set zx_pst_i to 0
        while zx_pst_i < length(zx_pst_text)
            if zx_char_at(zx_pst_text, zx_pst_i) is ")" then
                set zx_pst_last to zx_pst_i
            end
            set zx_pst_i to zx_pst_i + 1
        end
        if zx_pst_last < 0 or zx_pst_last + 1 >= length(zx_pst_text) then
            give back nothing
        end
        set zx_pst_rest to text.trim(text.slice(zx_pst_text, zx_pst_last + 1, length(zx_pst_text) - zx_pst_last - 1))
        set zx_pst_fields to []
        for each zx_pst_field in text.split(zx_pst_rest, " ")
            if text.trim(zx_pst_field) is not "" then
                set zx_pst_fields to push(zx_pst_fields, text.trim(zx_pst_field))
            end
        end
        if length(zx_pst_fields) <= 19 then
            give back nothing
        end
        return zx_int_in_range(zx_pst_fields[19], 0, MAX_SAFE_INTEGER)
    end
    to zx_pid_error_indicates_enoent(zx_pee_kind, zx_pee_msg, zx_pee_path)
        if zx_pee_kind is not "Io" then
            give back no
        end
        if not is_text(zx_pee_msg) or not is_text(zx_pee_path) or zx_pee_path is "" then
            give back no
        end
        set zx_pee_m to text.lowercase(zx_pee_msg)
        if zx_byte_length(zx_pee_m) > 1024 then
            give back no
        end
        set zx_pee_p to text.lowercase(zx_pee_path)
        if text.contains(zx_pee_m, zx_pee_p) is no then
            give back no
        end
        if text.contains(zx_pee_m, "no such file or directory") is yes then
            give back yes
        end
        if text.contains(zx_pee_m, "os error 2") is yes then
            give back yes
        end
        if text.contains(zx_pee_m, "enoent") is yes then
            give back yes
        end
        give back no
    end
    to zx_pid_alive(zx_pa_pid)
        if not is_number(zx_pa_pid) then
            give back yes
        end
        set zx_pa_int to zx_int_value(zx_pa_pid)
        if zx_pa_int is nothing or zx_pa_int <= 0 then
            give back yes
        end
        if is_record(zx_test_os_provider_get()) then
            set zx_pa_entry to zx_os_provider_pid_entry(zx_pa_int)
            if is_record(zx_pa_entry) and zx_get(zx_pa_entry, "alive", no) is yes then
                give back yes
            end
            give back no
        end
        if zx_self_proc_path("stat") is "" then
            // Cannot probe liveness without procfs: fail closed so live locks
            // are never stolen as stale.
            give back yes
        end
        set zx_pa_stat_path to "/proc/" + to_text(zx_pa_int) + "/stat"
        set zx_pa_handle to nothing
        try
            set zx_pa_handle to files.open_lines(zx_pa_stat_path)
            set zx_pa_result to zx_read_handle_bounded_text(zx_pa_handle, 65536)
            try
                files.close(zx_pa_handle)
            catch zx_pa_close_problem
            end
            if zx_pa_result.ok is yes and zx_byte_length(zx_pa_result.text) > 0 then
                give back yes
            end
            // An empty or oversized read does not prove ESRCH; fail closed as alive.
            give back yes
        catch error of Error zx_pa_problem
            if zx_pa_handle is not nothing then
                try
                    files.close(zx_pa_handle)
                catch zx_pa_close_problem
                end
            end
            // Only a typed ENOENT for this proc stat path positively proves
            // ESRCH. Recognize portable wordings (OS error 2 / ENOENT / no
            // such file) instead of coupling to one Rust error string, while
            // permission, hidepid, races, and other failures stay alive.
            set zx_pa_kind to zx_text_or(zx_get(zx_pa_problem, "kind", ""), "")
            set zx_pa_msg to text.lowercase(zx_text_or(zx_get(zx_pa_problem, "message", ""), ""))
            if zx_pa_kind is not "Io" or zx_byte_length(zx_pa_msg) > 1024 then
                give back yes
            end
            if zx_pid_error_indicates_enoent(zx_pa_kind, zx_pa_msg, zx_pa_stat_path) is no then
                give back yes
            end
            // Re-confirm absence so a wording collision can never steal a
            // live lock; when the stat path still exists, stay fail-closed.
            if files.exists(zx_pa_stat_path) is yes then
                give back yes
            end
            give back no
        end
    end
    to zx_parse_env_var_text(zx_pev_text, zx_pev_name)
        if not is_text(zx_pev_text) or zx_byte_length(zx_pev_text) > 1048576 or not is_text(zx_pev_name) or zx_pev_name is "" then
            give back ""
        end
        set zx_pev_value to ""
        for each zx_pev_entry in text.split(zx_pev_text, NUL_BYTE)
            set zx_pev_sep to text.index_of(zx_pev_entry, "=")
            if zx_pev_sep is not nothing then
                set zx_pev_key to text.slice(zx_pev_entry, 0, zx_pev_sep)
                if zx_pev_key is zx_pev_name then
                    set zx_pev_value to text.slice(zx_pev_entry, zx_pev_sep + 1, length(zx_pev_entry) - zx_pev_sep - 1)
                end
            end
        end
        // Validate the raw value exactly as stored. Trimming would rewrite a
        // legitimate path with surrounding spaces or hide control chars.
        if zx_pev_value is "" or text.starts_with(zx_pev_value, "/") is no or zx_text_has_control(zx_pev_value) then
            give back ""
        end
        if text.contains(zx_pev_value, NUL_BYTE) then
            give back ""
        end
        return zx_lexical_abs(zx_pev_value)
    end
    to zx_parse_home_env_text(zx_peh_text)
        give back zx_parse_env_var_text(zx_peh_text, "HOME")
    end
    to zx_env_candidate_text()
        set zx_ect_env to zx_read_self_proc_text("/proc/self/environ", 1048576)
        if zx_byte_length(zx_ect_env) <= 1048576 and zx_ect_env is not "" then
            give back zx_ect_env
        end
        set zx_ect_thread to zx_read_self_proc_text("/proc/thread-self/environ", 1048576)
        if zx_byte_length(zx_ect_thread) <= 1048576 then
            give back zx_ect_thread
        end
        give back ""
    end
    to zx_os_home_candidate()
        zx_test_provider_ensure()
        set zx_ohc_test_provider to zx_test_os_provider_cache
        if is_record(zx_ohc_test_provider) then
            set zx_ohc_home to zx_text_or(zx_get(zx_ohc_test_provider, "home", ""), "")
            if zx_ohc_home is "" or text.starts_with(zx_ohc_home, "/") is no or zx_text_has_control(zx_ohc_home) or text.contains(zx_ohc_home, NUL_BYTE) then
                give back ""
            end
            give back zx_lexical_abs(zx_ohc_home)
        end
        set zx_ohc_env to zx_env_candidate_text()
        if zx_ohc_env is "" or zx_byte_length(zx_ohc_env) > 1048576 then
            give back ""
        end
        give back zx_parse_home_env_text(zx_ohc_env)
    end
    to zx_home_dir()
        // HOME is only accepted after its real directory metadata proves a
        // non-shared, current-user-owned directory that group/other cannot
        // write. A metadata-less lstat fails closed. The explicit in-process
        // test provider is trusted only when it was set by the test itself.
        zx_test_provider_ensure()
        set zx_hd_provider to zx_test_os_provider_cache
        if is_record(zx_hd_provider) then
            set zx_hd_home to zx_text_or(zx_get(zx_hd_provider, "home", ""), "")
            if zx_hd_home is not "" and zx_hd_home is not "/" and text.starts_with(zx_hd_home, "/") is yes and zx_text_has_control(zx_hd_home) is no and text.contains(zx_hd_home, NUL_BYTE) is no then
                set zx_hd_home_abs to zx_lexical_abs(zx_hd_home)
                if zx_hd_home_abs is not "" and zx_hd_home_abs is not "/" then
                    set zx_hd_stat to zx_lstat_safe(zx_hd_home_abs)
                    if zx_hd_stat is not nothing and zx_directory_trusted_nonwritable(zx_hd_stat) is yes then
                        give back zx_hd_home_abs
                    end
                    // Provider roots may not exist as real dirs in minimal test
                    // environments; only trust them when provider metadata can
                    // prove a private owner-only directory identity.
                    set zx_hd_synth to zx_os_provider_apply_metadata_core(zx_hd_home_abs, {kind: "directory", is_symlink: no, size: 0}, no)
                    if is_record(zx_hd_synth) and zx_directory_trusted_nonwritable(zx_hd_synth) is yes then
                        give back zx_hd_home_abs
                    end
                    // Metadata failure always fails closed: a provider-declared
                    // home is never trusted without proven private metadata.
                end
            end
            set zx_hd_runtime to zx_user_runtime_root()
            if zx_hd_runtime is not "" then
                give back zx_hd_runtime
            end
            give back ""
        end
        set zx_hd_home to zx_os_home_candidate()
        if zx_hd_home is not "" and zx_hd_home is not "/" then
            set zx_hd_stat to zx_lstat_safe(zx_hd_home)
            if zx_hd_stat is not nothing and zx_directory_trusted_nonwritable(zx_hd_stat) is yes then
                give back zx_hd_home
            end
        end
        set zx_hd_runtime to zx_user_runtime_root()
        if zx_hd_runtime is not "" then
            give back zx_hd_runtime
        end
        give back ""
    end
    to zx_user_runtime_root()
        // The exact platform per-user runtime root is accepted only with
        // verified current-uid ownership and no group/other permissions.
        set zx_urr_uid to zx_current_uid()
        if zx_urr_uid is "" then
            give back ""
        end
        set zx_urr_primary to "/run/user/" + zx_urr_uid
        if zx_user_runtime_dir_exact(zx_urr_primary) is yes then
            give back zx_urr_primary
        end
        // Portable fallback: a verified XDG_RUNTIME_DIR with the same
        // current-uid, non-symlink, owner-only directory contract.
        set zx_urr_env_text to zx_env_candidate_text()
        set zx_urr_xdg to zx_parse_env_var_text(zx_urr_env_text, "XDG_RUNTIME_DIR")
        if zx_urr_xdg is "" or zx_urr_xdg is "/" or zx_state_root_path_allowed(zx_urr_xdg) is no then
            give back ""
        end
        if zx_path_has_symlink_component(zx_urr_xdg) is yes then
            give back ""
        end
        if zx_user_runtime_dir_exact(zx_urr_xdg) is no then
            give back ""
        end
        give back zx_urr_xdg
    end
    to zx_user_runtime_dir_exact(zx_urde_path)
        if not is_text(zx_urde_path) or zx_urde_path is "" then
            give back no
        end
        set zx_urde_abs to zx_lexical_abs(zx_urde_path)
        if zx_urde_abs is "" or zx_urde_abs is "/" or zx_urde_abs is not zx_urde_path then
            give back no
        end
        set zx_urde_meta to zx_lstat_safe(zx_urde_abs)
        if zx_urde_meta is nothing or zx_directory_trusted_nonwritable(zx_urde_meta) is no then
            give back no
        end
        set zx_urde_mode to zx_get(zx_urde_meta, "mode", nothing)
        if not is_number(zx_urde_mode) then
            give back no
        end
        if floor(zx_urde_mode) is not zx_urde_mode then
            give back no
        end
        if floor(zx_urde_mode) % 4096 is not 448 then
            give back no
        end
        give back yes
    end
    to zx_runtime_root_exact(zx_rre_path)
        if not is_text(zx_rre_path) or zx_rre_path is "" then
            give back no
        end
        set zx_rre_uid to zx_current_uid()
        if zx_rre_uid is "" then
            give back no
        end
        set zx_rre_abs to zx_lexical_abs(zx_rre_path)
        set zx_rre_primary to zx_lexical_abs("/run/user/" + zx_rre_uid)
        set zx_rre_runtime to zx_user_runtime_root()
        if zx_rre_primary is "" or zx_rre_abs is "" then
            give back no
        end
        if zx_rre_abs is not zx_rre_primary and zx_rre_abs is not zx_rre_runtime then
            give back no
        end
        give back zx_user_runtime_dir_exact(zx_rre_abs)
    end
    to zx_state_root_path_allowed(zx_srpa_path)
        if not is_text(zx_srpa_path) or zx_srpa_path is "" then
            give back no
        end
        if text.contains(zx_srpa_path, NUL_BYTE) or zx_text_has_control(zx_srpa_path) then
            give back no
        end
        set zx_srpa_abs to zx_lexical_abs(zx_srpa_path)
        if zx_srpa_abs is "" or zx_srpa_abs is "/" then
            give back no
        end
        // Lexical containment is checked directly against the constant root
        // list; zx_srpa_abs is already normalized (no dot segments, duplicate
        // separators, or trailing slash).
        for each zx_srpa_bad in ["/tmp", "/var/tmp", "/dev/shm", "/run/shm", "/srv", "/opt", "/mnt", "/media", "/etc", "/usr", "/bin", "/sbin", "/lib", "/lib64", "/boot", "/sys", "/proc", "/dev", "/root"]
            if zx_srpa_abs is zx_srpa_bad or text.starts_with(zx_srpa_abs, zx_srpa_bad + "/") then
                if zx_srpa_bad is not "/root" then
                    give back no
                end
            end
        end
        // /var is reserved system state except for the supported /var/home
        // per-user home layout (for example Fedora Silverblue /var/home/user).
        if (zx_srpa_abs is "/var" or text.starts_with(zx_srpa_abs, "/var/")) and zx_srpa_abs is not "/var/home" and text.starts_with(zx_srpa_abs, "/var/home/") is no then
            give back no
        end
        if (zx_srpa_abs is "/root" or text.starts_with(zx_srpa_abs, "/root/")) and zx_current_uid() is not "0" then
            give back no
        end
        give back yes
    end
    to zx_trusted_state_root_for(zx_tsr_path)
        if not is_text(zx_tsr_path) or zx_tsr_path is "" then
            give back ""
        end
        if text.contains(zx_tsr_path, NUL_BYTE) or zx_text_has_control(zx_tsr_path) then
            give back ""
        end
        set zx_tsr_abs to zx_lexical_abs(zx_tsr_path)
        if zx_tsr_abs is "" or zx_tsr_abs is "/" then
            give back ""
        end
        if zx_state_root_path_allowed(zx_tsr_abs) is no then
            give back ""
        end
        set zx_tsr_uid to zx_current_uid()
        if zx_path_under_root(zx_tsr_abs, "/run/user") is yes then
            if zx_tsr_uid is "" then
                give back ""
            end
            set zx_tsr_runtime to "/run/user/" + zx_tsr_uid
            if zx_path_under_root(zx_tsr_abs, zx_tsr_runtime) is no then
                give back ""
            end
            if zx_runtime_root_exact(zx_tsr_runtime) is no then
                give back ""
            end
            return zx_tsr_runtime
        end
        set zx_tsr_runtime to zx_user_runtime_root()
        if zx_tsr_runtime is not "" and zx_path_under_root(zx_tsr_abs, zx_tsr_runtime) is yes then
            return zx_tsr_runtime
        end
        set zx_tsr_home to zx_home_dir()
        if zx_tsr_home is not "" and zx_path_under_root(zx_tsr_abs, zx_tsr_home) is yes then
            return zx_tsr_home
        end
        give back ""
    end
    to zx_state_root_trusted(zx_srt_path)
        give back zx_trusted_state_root_for(zx_srt_path) is not ""
    end
    to zx_ancestors_trusted_from_root(zx_atf_path, zx_atf_root)
        if not is_text(zx_atf_path) or not is_text(zx_atf_root) or zx_atf_root is "" or zx_atf_root is "/" then
            give back no
        end
        set zx_atf_abs to zx_lexical_abs(zx_atf_path)
        set zx_atf_root_abs to zx_lexical_abs(zx_atf_root)
        if zx_atf_abs is "" or zx_atf_root_abs is "" or zx_path_under_root(zx_atf_abs, zx_atf_root_abs) is no then
            give back no
        end
        // Validate the exact trusted root itself and every directory component
        // down to the immediate parent. Missing intermediates, symlinks, wrong
        // ownership, or group/other-writable directories all fail closed.
        set zx_atf_root_stat to zx_lstat_safe(zx_atf_root_abs)
        if zx_atf_root_stat is nothing or zx_directory_trusted_nonwritable(zx_atf_root_stat) is no then
            give back no
        end
        set zx_atf_rel to ""
        if zx_atf_abs is not zx_atf_root_abs then
            set zx_atf_rel to text.slice(zx_atf_abs, length(zx_atf_root_abs) + 1, length(zx_atf_abs) - length(zx_atf_root_abs) - 1)
        end
        set zx_atf_parts to []
        if zx_atf_rel is not "" then
            set zx_atf_parts to text.split(zx_atf_rel, "/")
        end
        // The final component is the state leaf (or candidate leaf); validate
        // every component before it. If the caller already passed a parent
        // directory path, the loop validates all of its components too below.
        set zx_atf_prefix to zx_atf_root_abs
        set zx_atf_count to length(zx_atf_parts)
        set zx_atf_i to 0
        while zx_atf_i < zx_atf_count - 1
            if zx_atf_parts[zx_atf_i] is not "" then
                set zx_atf_prefix to zx_atf_prefix + "/" + zx_atf_parts[zx_atf_i]
                set zx_atf_meta to zx_lstat_safe(zx_atf_prefix)
                if zx_atf_meta is nothing or zx_directory_trusted_nonwritable(zx_atf_meta) is no then
                    give back no
                end
            end
            set zx_atf_i to zx_atf_i + 1
        end
        give back yes
    end
    to zx_per_user_root_exact(zx_pure_path)
        if not is_text(zx_pure_path) or zx_pure_path is "" then
            give back no
        end
        set zx_pure_abs to zx_lexical_abs(zx_pure_path)
        if zx_pure_abs is "" or zx_pure_abs is "/" then
            give back no
        end
        zx_test_provider_ensure()
        set zx_pure_provider to zx_test_os_provider_cache
        if is_record(zx_pure_provider) then
            set zx_pure_home to zx_text_or(zx_get(zx_pure_provider, "home", ""), "")
            if zx_pure_home is not "" and zx_pure_abs is zx_lexical_abs(zx_pure_home) then
                set zx_pure_stat to zx_lstat_safe(zx_pure_abs)
                if zx_pure_stat is nothing then
                    set zx_pure_stat to zx_os_provider_apply_metadata_core(zx_pure_abs, {kind: "directory", is_symlink: no, size: 0}, no)
                end
                if is_record(zx_pure_stat) and zx_directory_trusted_nonwritable(zx_pure_stat) is yes then
                    give back yes
                end
            end
            set zx_pure_runtime to zx_user_runtime_root()
            if zx_pure_runtime is not "" and zx_pure_abs is zx_lexical_abs(zx_pure_runtime) and zx_runtime_root_exact(zx_pure_runtime) is yes then
                give back yes
            end
            give back no
        end
        set zx_pure_home to zx_home_dir()
        if zx_pure_home is not "" and zx_pure_abs is zx_lexical_abs(zx_pure_home) then
            give back yes
        end
        set zx_pure_runtime to zx_user_runtime_root()
        if zx_pure_runtime is not "" and zx_pure_abs is zx_lexical_abs(zx_pure_runtime) and zx_runtime_root_exact(zx_pure_runtime) is yes then
            give back yes
        end
        give back no
    end
    to zx_per_user_path_with(zx_puw_home, zx_puw_uid, zx_puw_name)
        if not is_text(zx_puw_name) or zx_puw_name is "" or text.contains(zx_puw_name, "/") or text.contains(zx_puw_name, NUL_BYTE) or zx_text_has_control(zx_puw_name) or zx_puw_name is "." or zx_puw_name is ".." then
            give back ""
        end
        if is_text(zx_puw_home) and zx_puw_home is not "" then
            set zx_puw_home_abs to zx_lexical_abs(zx_puw_home)
            if zx_puw_home_abs is not "" and zx_puw_home_abs is not "/" then
                return zx_lexical_abs(zx_puw_home_abs + "/" + zx_puw_name)
            end
        end
        set zx_puw_runtime to zx_user_runtime_root()
        if zx_puw_runtime is "" then
            give back ""
        end
        return zx_lexical_abs(zx_puw_runtime + "/" + zx_puw_name)
    end
    to zx_per_user_path(zx_pup_name)
        give back zx_per_user_path_with(zx_home_dir(), zx_current_uid(), zx_pup_name)
    end
    to zx_remove_quiet(zx_rq_path)
        if not is_text(zx_rq_path) or text.trim(zx_rq_path) is "" then
            give back nothing
        end
        if zx_lstat_basic(zx_rq_path) is nothing then
            give back nothing
        end
        try
            files.delete(zx_rq_path)
        catch zx_rq_problem
        end
        give back nothing
    end
    to zx_parent_path_trusted(zx_ppt_path)
        if not is_text(zx_ppt_path) or zx_ppt_path is "" then
            give back no
        end
        if text.contains(zx_ppt_path, NUL_BYTE) or zx_text_has_control(zx_ppt_path) or zx_byte_length(zx_ppt_path) > MAX_PATH_LENGTH then
            give back no
        end
        set zx_ppt_abs to zx_lexical_abs(zx_ppt_path)
        if zx_ppt_abs is "" or zx_ppt_abs is "/" then
            give back no
        end
        set zx_ppt_raw to path.parent(zx_ppt_abs)
        if zx_ppt_raw is nothing then
            give back no
        end
        set zx_ppt_parent to to_text(zx_ppt_raw)
        if zx_ppt_parent is "" or zx_ppt_parent is zx_ppt_abs then
            give back no
        end
        // The trusted root check rejects shared/system roots and foreign
        // homes; every ancestor from that exact root through the immediate
        // parent must present trusted non-symlink directory metadata.
        set zx_ppt_root to ""
        if zx_per_user_root_exact(zx_ppt_parent) is yes and zx_state_root_path_allowed(zx_ppt_parent) is yes then
            set zx_ppt_root to zx_lexical_abs(zx_ppt_parent)
        else
            set zx_ppt_root to zx_trusted_state_root_for(zx_ppt_parent)
        end
        if zx_ppt_root is "" then
            give back no
        end
        if zx_path_under_root(zx_ppt_parent, zx_ppt_root) is no then
            give back no
        end
        // Walk every component once. Components above the trusted root only
        // need the symlink check; root through immediate parent must also
        // present trusted non-writable directory metadata; the leaf only
        // needs the symlink check here.
        set zx_ppt_prefix to ""
        set zx_ppt_parts to text.split(zx_ppt_abs, "/")
        set zx_ppt_n to length(zx_ppt_parts)
        set zx_ppt_i to 0
        set zx_ppt_seen_root to no
        while zx_ppt_i < zx_ppt_n
            set zx_ppt_part to zx_ppt_parts[zx_ppt_i]
            if zx_ppt_part is not "" then
                set zx_ppt_prefix to zx_ppt_prefix + "/" + zx_ppt_part
                set zx_ppt_is_leaf to zx_ppt_i is zx_ppt_n - 1
                set zx_ppt_under_root to zx_ppt_seen_root
                if zx_ppt_prefix is zx_ppt_root then
                    set zx_ppt_under_root to yes
                    set zx_ppt_seen_root to yes
                end
                if zx_ppt_is_leaf is yes then
                    set zx_ppt_meta to zx_lstat_basic(zx_ppt_prefix)
                    if zx_ppt_meta is not nothing then
                        if zx_ppt_meta.is_symlink is yes or zx_ppt_meta.kind is "symlink" then
                            give back no
                        end
                    end
                else if zx_ppt_under_root is yes then
                    set zx_ppt_meta to zx_lstat_safe(zx_ppt_prefix)
                    if zx_ppt_meta is nothing or zx_directory_trusted_nonwritable(zx_ppt_meta) is no then
                        give back no
                    end
                else
                    set zx_ppt_meta to zx_lstat_basic(zx_ppt_prefix)
                    if zx_ppt_meta is not nothing then
                        if zx_ppt_meta.is_symlink is yes or zx_ppt_meta.kind is "symlink" then
                            give back no
                        end
                    end
                end
                if zx_ppt_prefix is zx_ppt_parent and zx_ppt_is_leaf is no then
                    set zx_ppt_last_stat to zx_ppt_meta
                end
            end
            set zx_ppt_i to zx_ppt_i + 1
        end
        if zx_ppt_seen_root is no then
            give back no
        end
        // zx_ppt_parent is an ancestor of the leaf, so it was validated as a
        // trusted directory in the loop above.
        give back yes
    end
    to zx_state_namespace_parts(zx_snp_path, zx_snp_require_symlink_check)
        if not is_text(zx_snp_path) or zx_snp_path is "" then
            give back {ok: no, abs: "", name: ""}
        end
        if text.contains(zx_snp_path, NUL_BYTE) or zx_text_has_control(zx_snp_path) or zx_byte_length(zx_snp_path) > MAX_PATH_LENGTH then
            give back {ok: no, abs: "", name: ""}
        end
        set zx_snp_abs to zx_lexical_abs(zx_snp_path)
        if zx_snp_abs is "" or zx_snp_abs is "/" then
            give back {ok: no, abs: "", name: ""}
        end
        set zx_snp_parent_raw to path.parent(zx_snp_abs)
        if zx_snp_parent_raw is nothing then
            give back {ok: no, abs: "", name: ""}
        end
        set zx_snp_parent to to_text(zx_snp_parent_raw)
        if zx_per_user_root_exact(zx_snp_parent) is no or zx_state_root_path_allowed(zx_snp_parent) is no then
            give back {ok: no, abs: "", name: ""}
        end
        if zx_snp_require_symlink_check is yes and zx_path_has_symlink_component(zx_snp_abs) is yes then
            give back {ok: no, abs: "", name: ""}
        end
        set zx_snp_name_raw to path.filename(zx_snp_abs)
        if zx_snp_name_raw is nothing then
            give back {ok: no, abs: "", name: ""}
        end
        set zx_snp_name to to_text(zx_snp_name_raw)
        if zx_snp_name is "" or zx_snp_name is "." or zx_snp_name is ".." or text.contains(zx_snp_name, "/") or text.contains(zx_snp_name, NUL_BYTE) or zx_text_has_control(zx_snp_name) then
            give back {ok: no, abs: "", name: ""}
        end
        give back {ok: yes, abs: zx_snp_abs, name: zx_snp_name}
    end
    to zx_app_state_name_allowed(zx_asan_name)
        if text.starts_with(zx_asan_name, ".zoxide.key") then
            give back no
        end
        if text.starts_with(zx_asan_name, ".zoxide") is yes then
            give back yes
        end
        if text.starts_with(zx_asan_name, ".zx_") is yes then
            give back yes
        end
        give back no
    end
    to zx_key_state_name_allowed(zx_ksn_name)
        if zx_ksn_name is ".zoxide.key" then
            give back yes
        end
        if zx_ksn_name is ".zoxide.key.lock" then
            give back yes
        end
        if text.starts_with(zx_ksn_name, ".zoxide.key.lock.") is yes then
            give back yes
        end
        if text.starts_with(zx_ksn_name, ".zoxide.key.incomplete.") is yes then
            give back yes
        end
        give back no
    end
    to zx_private_state_path_trusted(zx_psp_path)
        if not is_text(zx_psp_path) or zx_psp_path is "" then
            give back no
        end
        if text.contains(zx_psp_path, NUL_BYTE) or zx_text_has_control(zx_psp_path) then
            give back no
        end
        if zx_byte_length(zx_psp_path) > MAX_PATH_LENGTH then
            give back no
        end
        // Restrict every state operation to the immediate app-owned child
        // namespace (including the narrow internal key lock/tomb namespace),
        // then validate the full parent ancestry and metadata. Parent trust
        // performs the component symlink check, so skip the duplicate walk.
        set zx_psp_parts to zx_state_namespace_parts(zx_psp_path, no)
        if zx_psp_parts.ok is no then
            give back no
        end
        if zx_app_state_name_allowed(zx_psp_parts.name) is no and zx_key_state_name_allowed(zx_psp_parts.name) is no then
            give back no
        end
        if zx_parent_path_trusted(zx_psp_parts.abs) is no then
            give back no
        end
        // An existing leaf must itself be a non-symlink regular file with
        // verified private metadata. Missing leaves are allowed here because
        // create paths use this predicate before exclusive publication; every
        // read/remove/write syscall still performs its own fail-closed checks.
        set zx_psp_leaf to zx_lstat_basic(zx_psp_parts.abs)
        if zx_psp_leaf is not nothing then
            if zx_get(zx_psp_leaf, "is_symlink", no) is yes or zx_get(zx_psp_leaf, "kind", "") is not "file" then
                give back no
            end
            if zx_stat_private_for_path(zx_psp_parts.abs, zx_psp_leaf) is no then
                give back no
            end
        end
        give back yes
    end
    to zx_app_state_target_allowed(zx_astat_path)
        // State writes, quarantine, restore, and export are restricted to the
        // immediate child names owned by this app in the verified per-user
        // state root. Nested private files (for example ~/.ssh/authorized_keys)
        // and the integrity key namespace (.zoxide.key*) can never be targets.
        set zx_astat_parts to zx_state_namespace_parts(zx_astat_path, yes)
        if zx_astat_parts.ok is no then
            give back no
        end
        if zx_app_state_name_allowed(zx_astat_parts.name) is no then
            give back no
        end
        give back yes
    end
    to zx_key_namespace_allowed(zx_kna_path)
        set zx_kna_parts to zx_state_namespace_parts(zx_kna_path, yes)
        if zx_kna_parts.ok is no then
            give back no
        end
        if zx_key_state_name_allowed(zx_kna_parts.name) is no then
            give back no
        end
        give back yes
    end
    to zx_state_namespace_allowed(zx_sna_path)
        set zx_sna_parts to zx_state_namespace_parts(zx_sna_path, yes)
        if zx_sna_parts.ok is no then
            give back no
        end
        if zx_app_state_name_allowed(zx_sna_parts.name) is yes then
            give back yes
        end
        give back zx_key_state_name_allowed(zx_sna_parts.name)
    end
    to zx_stat_private_for_path(zx_spfp_path, zx_spfp_stat)
        // Strict metadata-only policy: absent or partial mode/uid always
        // fails closed, regardless of the lexical path.
        if not is_record(zx_spfp_stat) then
            give back no
        end
        give back zx_stat_private_ok(zx_spfp_stat, yes)
    end
    to zx_private_status_ok(zx_pso_path, zx_pso_status)
        if not is_record(zx_pso_status) then
            give back no
        end
        if zx_get(zx_pso_status, "exists", no) is no or zx_get(zx_pso_status, "ok", no) is no then
            give back no
        end
        set zx_pso_stat to zx_get(zx_pso_status, "stat", nothing)
        if not is_record(zx_pso_stat) then
            give back no
        end
        if zx_stat_private_for_path(zx_pso_path, zx_pso_stat) is no then
            give back no
        end
        give back yes
    end
    to zx_stage_private_copy(zx_spc_path, zx_spc_text)
        // Publish the complete payload with one exclusive create and pinned
        // verification. There is no placeholder-then-write window.
        if not is_text(zx_spc_path) or zx_spc_path is "" or not is_text(zx_spc_text) then
            give back no
        end
        if zx_byte_length(zx_spc_path) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_private_state_path_trusted(zx_spc_path) is no then
            give back no
        end
        give back zx_create_private_file(zx_spc_path, zx_spc_text)
    end
    to zx_remove_exact_private_text(zx_ret_path, zx_ret_text)
        give back zx_remove_exact_private_text_limited(zx_ret_path, zx_ret_text, MAX_DB_BYTES)
    end
    to zx_remove_exact_private_text_limited(zx_ret_path, zx_ret_text, zx_ret_limit)
        if not is_text(zx_ret_path) or zx_ret_path is "" or not is_text(zx_ret_text) then
            give back no
        end
        set zx_ret_max to zx_int_in_range(zx_ret_limit, 0, MAX_DB_BYTES)
        if zx_ret_max is nothing then
            give back no
        end
        if zx_byte_length(zx_ret_text) > zx_ret_max then
            give back no
        end
        if zx_private_state_path_trusted(zx_ret_path) is no then
            give back no
        end
        set zx_ret_real to ""
        try
            set zx_ret_real to to_text(path.realpath(zx_ret_path))
        catch zx_ret_real_problem
            set zx_ret_real to ""
        end
        if zx_ret_real is "" or zx_ret_real is not zx_ret_path then
            give back no
        end
        set zx_ret_before to zx_fd_names_for_path(zx_ret_real)
        if zx_ret_before is nothing then
            give back no
        end
        set zx_ret_handle to nothing
        try
            set zx_ret_handle to files.open_lines(zx_ret_path)
        catch zx_ret_open_problem
            set zx_ret_handle to nothing
        end
        if zx_ret_handle is nothing then
            give back no
        end
        set zx_ret_after to zx_fd_names_for_path(zx_ret_real)
        if zx_ret_after is nothing then
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back no
        end
        set zx_ret_new to zx_fd_new_names(zx_ret_before, zx_ret_after)
        if zx_ret_new is nothing then
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back no
        end
        set zx_ret_fd_name to ""
        set zx_ret_matches to 0
        for each zx_ret_cand in zx_ret_new
            set zx_ret_cand_path to zx_fd_entry_path(zx_ret_cand)
            if zx_ret_cand_path is "" then
                try
                    files.close(zx_ret_handle)
                catch zx_ret_close_problem
                end
                give back no
            end
            set zx_ret_cand_ok to no
            try
                if path.same_file(zx_ret_cand_path, zx_ret_real) is yes then
                    set zx_ret_cand_ok to yes
                end
            catch zx_ret_match_problem
            end
            if zx_ret_cand_ok is yes then
                set zx_ret_matches to zx_ret_matches + 1
                if zx_ret_fd_name is "" then
                    set zx_ret_fd_name to zx_ret_cand
                end
            end
        end
        if zx_ret_matches is not 1 or zx_ret_fd_name is "" then
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back no
        end
        set zx_ret_fd_path to zx_fd_entry_path(zx_ret_fd_name)
        if zx_ret_fd_path is "" then
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back no
        end
        // Keep zx_ret_handle unconsumed as the descriptor identity anchor.
        // Redblue auto-closes a line handle once next_line reaches EOF, so the
        // content stream must be a separate descriptor opened through the
        // pinned /proc/self/fd path.
        set zx_ret_stream to nothing
        try
            set zx_ret_stream to files.open_lines(zx_ret_fd_path)
        catch zx_ret_stream_problem
            set zx_ret_stream to nothing
        end
        if zx_ret_stream is nothing then
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back no
        end
        set zx_ret_lines to []
        set zx_ret_bytes to 0
        set zx_ret_failed to no
        set zx_ret_keep to yes
        while zx_ret_keep is yes
            set zx_ret_line to nothing
            try
                set zx_ret_line to files.next_line(zx_ret_stream)
            catch zx_ret_next_problem
                set zx_ret_failed to yes
                set zx_ret_keep to no
            end
            if zx_ret_failed is no then
                if zx_ret_line is nothing then
                    set zx_ret_keep to no
                else if is_text(zx_ret_line) is no then
                    set zx_ret_failed to yes
                    set zx_ret_keep to no
                else
                    set zx_ret_line_bytes to zx_byte_length(zx_ret_line)
                    if zx_ret_line_bytes > zx_ret_max or zx_ret_line_bytes > MAX_STREAM_LINE_BYTES then
                        set zx_ret_failed to yes
                        set zx_ret_keep to no
                    else
                        if length(zx_ret_lines) > 0 then
                            set zx_ret_bytes to zx_ret_bytes + 1
                        end
                        set zx_ret_bytes to zx_ret_bytes + zx_ret_line_bytes
                        if zx_ret_bytes > zx_ret_max then
                            set zx_ret_failed to yes
                            set zx_ret_keep to no
                        else
                            set zx_ret_lines to push(zx_ret_lines, zx_ret_line)
                        end
                    end
                end
            end
        end
        try
            files.close(zx_ret_stream)
        catch zx_ret_close_problem
        end
        set zx_ret_raw to zx_lock_normalize_raw(text.join(zx_ret_lines, "\n"))
        set zx_ret_expected to zx_lock_normalize_raw(zx_ret_text)
        if zx_ret_failed is yes or zx_ret_raw is not zx_ret_expected then
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back no
        end
        set zx_ret_tomb to zx_ret_path + ".remove." + hash.sha256(zx_ret_fd_name + ":" + zx_unique_token())
        set zx_ret_renamed to no
        try
            files.rename(zx_ret_path, zx_ret_tomb)
            set zx_ret_renamed to yes
        catch zx_ret_rename_problem
            set zx_ret_renamed to no
        end
        if zx_ret_renamed is no then
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back no
        end
        set zx_ret_ours to no
        try
            if path.same_file(zx_ret_fd_path, zx_ret_tomb) is yes then
                set zx_ret_tomb_read to zx_read_bounded_regular_file(zx_ret_tomb, zx_ret_max)
                if zx_ret_tomb_read.ok is yes and zx_lock_normalize_raw(zx_ret_tomb_read.text) is zx_ret_expected then
                    set zx_ret_ours to yes
                end
            end
        catch zx_ret_verify_problem
            set zx_ret_ours to no
        end
        if zx_ret_ours is yes then
            zx_remove_quiet(zx_ret_tomb)
            try
                files.close(zx_ret_handle)
            catch zx_ret_close_problem
            end
            give back yes
        end
        zx_lock_restore_detached(zx_ret_tomb, zx_ret_path)
        try
            files.close(zx_ret_handle)
        catch zx_ret_close_problem
        end
        give back no
    end
    to zx_create_private_file(zx_cpf_path, zx_cpf_text)
        give back zx_create_private_file_hooked(zx_cpf_path, zx_cpf_text, {})
    end
    to zx_private_path_matches_stat(zx_ppms_path, zx_ppms_stat)
        if not is_text(zx_ppms_path) or not is_record(zx_ppms_stat) then
            give back no
        end
        set zx_ppms_status to zx_regular_file_status(zx_ppms_path)
        if zx_ppms_status.exists is no or zx_ppms_status.ok is no then
            give back no
        end
        give back zx_stat_identity_matches(zx_ppms_stat, zx_get(zx_ppms_status, "stat", nothing))
    end
    to zx_private_cleanup_created(zx_pcc_path, zx_pcc_text, zx_pcc_stat)
        // Remove only a path that still carries the exact inode identity
        // observed for our exclusive creation and exact expected bytes. Any
        // concurrent replacement is preserved untouched.
        if zx_private_path_matches_stat(zx_pcc_path, zx_pcc_stat) is no then
            give back no
        end
        give back zx_remove_exact_private_text_limited(zx_pcc_path, zx_pcc_text, MAX_DB_BYTES)
    end
    to zx_create_private_file_hooked(zx_cpf_path, zx_cpf_text, zx_cpf_hooks)
        // Publish the complete payload with O_CREAT|O_EXCL directly at the
        // destination. No placeholder is reserved and no overwrite-capable
        // rename is ever used, so a concurrent creator cannot be clobbered.
        if not is_text(zx_cpf_path) or zx_cpf_path is "" or not is_text(zx_cpf_text) then
            give back no
        end
        if zx_byte_length(zx_cpf_path) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_private_state_path_trusted(zx_cpf_path) is no then
            give back no
        end
        if zx_lstat_basic(zx_cpf_path) is not nothing then
            give back no
        end
        // When explicit provider metadata is active, fail closed before
        // creating a file whose projected metadata would not be private.
        zx_test_provider_ensure()
        set zx_cpf_provider to zx_test_os_provider_cache
        if is_record(zx_cpf_provider) then
            set zx_cpf_synth to zx_os_provider_apply_metadata_core(zx_cpf_path, {kind: "file", is_symlink: no, size: 0}, no)
            if is_record(zx_cpf_synth) then
                if zx_stat_private_for_path(zx_cpf_path, zx_cpf_synth) is no then
                    give back no
                end
            end
        end
        set zx_cpf_created to no
        try
            if files.create_exclusive(zx_cpf_path, zx_cpf_text, 384) is yes then
                set zx_cpf_created to yes
            end
        catch zx_cpf_create_problem
            set zx_cpf_created to no
        end
        if zx_cpf_created is no then
            give back no
        end
        set zx_cpf_post to zx_regular_file_status(zx_cpf_path)
        set zx_cpf_post_stat to zx_get(zx_cpf_post, "stat", nothing)
        if zx_cpf_post.exists is no or zx_cpf_post.ok is no or zx_number_or(zx_get(zx_cpf_post, "stat", {}).size, -1) is not zx_byte_length(zx_cpf_text) or zx_private_status_ok(zx_cpf_path, zx_cpf_post) is no then
            zx_private_cleanup_created(zx_cpf_path, zx_cpf_text, zx_cpf_post_stat)
            give back no
        end
        // Test-only deterministic window between the creation metadata check
        // and opening the pinned descriptor. Production passes no hooks.
        set zx_cpf_hook_post to zx_get(zx_cpf_hooks, "replace_after_create_status", "")
        if is_text(zx_cpf_hook_post) and zx_cpf_hook_post is not "" then
            try
                files.write(zx_cpf_path, zx_cpf_hook_post)
            catch zx_cpf_hook_problem
            end
        end
        // Pin the created inode and verify the exact expected payload before
        // publishing success. A concurrent same-size replacement must never be
        // mistaken for our exclusive creation.
        set zx_cpf_anchor to zx_anchor_regular_handle(zx_cpf_path, yes)
        if zx_cpf_anchor.ok is no then
            // Only clean up when the path still carries the identity observed
            // immediately after our exclusive create; otherwise preserve a
            // concurrent replacement.
            zx_private_cleanup_created(zx_cpf_path, zx_cpf_text, zx_cpf_post_stat)
            give back no
        end
        if zx_stat_identity_matches(zx_cpf_post_stat, zx_get(zx_cpf_anchor, "stat", nothing)) is no then
            // The path no longer resolves to the inode whose metadata was
            // observed immediately after creation. Preserve it and fail.
            zx_anchor_close(zx_cpf_anchor)
            give back no
        end
        set zx_cpf_pin_read to zx_str_stream_fd_text(zx_cpf_anchor.fd_path, zx_byte_length(zx_cpf_text))
        set zx_cpf_same_path to zx_anchor_still_at_path(zx_cpf_anchor, zx_cpf_path, yes)
        set zx_cpf_anchor_stat to zx_get(zx_cpf_anchor, "stat", nothing)
        zx_anchor_close(zx_cpf_anchor)
        if zx_cpf_pin_read.ok is no or zx_lock_normalize_raw(zx_cpf_pin_read.text) is not zx_lock_normalize_raw(zx_cpf_text) then
            if zx_cpf_same_path is yes then
                zx_private_cleanup_created(zx_cpf_path, zx_cpf_text, zx_cpf_anchor_stat)
            end
            give back no
        end
        if zx_cpf_same_path is no then
            give back no
        end
        give back yes
    end
    to zx_repair_private_file(zx_rpv_path, zx_rpv_text)
        if not is_text(zx_rpv_path) or zx_rpv_path is "" or not is_text(zx_rpv_text) then
            give back no
        end
        if zx_byte_length(zx_rpv_path) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_private_state_path_trusted(zx_rpv_path) is no then
            give back no
        end
        set zx_rpv_before to zx_regular_file_status(zx_rpv_path)
        if zx_rpv_before.ok is no then
            give back no
        end
        if zx_get(zx_rpv_before, "exists", no) is no then
            // Missing files are published with one exclusive create; there is
            // no rename or overwrite path at all.
            give back zx_create_private_file(zx_rpv_path, zx_rpv_text)
        end
        // Existing files are only accepted when their private metadata and
        // exact anchored payload already match. Never replace a different or
        // concurrently updated file.
        if zx_private_status_ok(zx_rpv_path, zx_rpv_before) is no then
            give back no
        end
        set zx_rpv_current to zx_read_anchored_regular(zx_rpv_path, zx_byte_length(zx_rpv_text))
        if zx_rpv_current.ok is no or zx_rpv_current.text is not zx_rpv_text then
            give back no
        end
        set zx_rpv_after to zx_regular_file_status(zx_rpv_path)
        if zx_rpv_after.exists is no or zx_rpv_after.ok is no or zx_private_status_ok(zx_rpv_path, zx_rpv_after) is no then
            give back no
        end
        if zx_stat_identity_matches(zx_get(zx_rpv_before, "stat", nothing), zx_get(zx_rpv_after, "stat", nothing)) is no then
            give back no
        end
        give back yes
    end
    to zx_stat_identity_matches(zx_sim_pre, zx_sim_post)
        if not is_record(zx_sim_pre) or not is_record(zx_sim_post) then
            give back no
        end
        for each zx_sim_key in ["kind", "is_symlink", "mode", "uid", "ino", "inode", "dev", "device", "size"]
            set zx_sim_a to zx_get(zx_sim_pre, zx_sim_key, nothing)
            set zx_sim_b to zx_get(zx_sim_post, zx_sim_key, nothing)
            if zx_sim_a is not nothing or zx_sim_b is not nothing then
                if zx_sim_a is nothing or zx_sim_b is nothing then
                    give back no
                end
                if to_text(zx_sim_a) is not to_text(zx_sim_b) then
                    give back no
                end
            end
        end
        give back yes
    end
    to zx_fdinfo_inode(zx_fdi_path)
        give back zx_fdinfo_field(zx_fdi_path, "ino:")
    end
    to zx_fd_pinned_verify(zx_fpv_fd_path, zx_fpv_path, zx_fpv_pre_stat, zx_fpv_private)
        if not is_text(zx_fpv_fd_path) or not is_text(zx_fpv_path) or not is_record(zx_fpv_pre_stat) then
            give back no
        end
        set zx_fpv_real to ""
        try
            set zx_fpv_real to to_text(path.realpath(zx_fpv_fd_path))
        catch zx_fpv_real_problem
            set zx_fpv_real to ""
        end
        if zx_fpv_real is "" or zx_fpv_real is not zx_fpv_path then
            give back no
        end
        set zx_fpv_same to no
        try
            if path.same_file(zx_fpv_fd_path, zx_fpv_path) is yes then
                set zx_fpv_same to yes
            end
        catch zx_fpv_same_problem
            set zx_fpv_same to no
        end
        if zx_fpv_same is no then
            give back no
        end
        set zx_fpv_post to zx_regular_file_status(zx_fpv_path)
        if zx_fpv_post.exists is no or zx_fpv_post.ok is no then
            give back no
        end
        if zx_fpv_private is yes and zx_stat_private_for_path(zx_fpv_path, zx_fpv_post.stat) is no then
            give back no
        end
        if zx_stat_identity_matches(zx_fpv_pre_stat, zx_fpv_post.stat) is no then
            give back no
        end
        set zx_fpv_pre_ino to zx_get(zx_fpv_pre_stat, "ino", zx_get(zx_fpv_pre_stat, "inode", nothing))
        if zx_fpv_pre_ino is not nothing then
            set zx_fpv_fd_ino to zx_fdinfo_inode(zx_fpv_fd_path)
            if zx_fpv_fd_ino is "" or zx_fpv_fd_ino is not to_text(zx_fpv_pre_ino) then
                give back no
            end
        end
        give back yes
    end
    to zx_anchor_regular_handle(zx_arh_path, zx_arh_private)
        // Open a regular file and pin its exact inode through /proc/self/fd.
        // The caller keeps the returned handle open across rename/delete and
        // verifies path.same_file against the pinned descriptor afterwards.
        set zx_arh_result to {ok: no, handle: nothing, fd_path: "", stat: nothing, message: ""}
        if not is_text(zx_arh_path) or zx_arh_path is "" then
            set zx_arh_result.message to "path is invalid"
            give back zx_arh_result
        end
        set zx_arh_status to zx_regular_file_status(zx_arh_path)
        if zx_arh_status.exists is no or zx_arh_status.ok is no then
            set zx_arh_result.message to zx_text_or(zx_get(zx_arh_status, "message", ""), "path is not a regular file")
            give back zx_arh_result
        end
        if zx_arh_private is yes and zx_stat_private_for_path(zx_arh_path, zx_arh_status.stat) is no then
            set zx_arh_result.message to "file permissions are not private"
            give back zx_arh_result
        end
        set zx_arh_real to ""
        try
            set zx_arh_real to to_text(path.realpath(zx_arh_path))
        catch error of Error zx_arh_real_problem
            set zx_arh_real to ""
        end
        if zx_arh_real is "" or zx_arh_real is not zx_arh_path then
            set zx_arh_result.message to "path changed before open"
            give back zx_arh_result
        end
        set zx_arh_before to zx_fd_names_for_path(zx_arh_real)
        if zx_arh_before is nothing then
            set zx_arh_result.message to "cannot verify opened file"
            give back zx_arh_result
        end
        set zx_arh_handle to nothing
        try
            set zx_arh_handle to files.open_lines(zx_arh_path)
        catch error of Error zx_arh_open_problem
            set zx_arh_handle to nothing
        end
        if zx_arh_handle is nothing then
            set zx_arh_result.message to "cannot open file"
            give back zx_arh_result
        end
        set zx_arh_after to zx_fd_names_for_path(zx_arh_real)
        if zx_arh_after is nothing then
            try
                files.close(zx_arh_handle)
            catch error of Error zx_arh_close_problem
            end
            set zx_arh_result.message to "cannot verify opened file"
            give back zx_arh_result
        end
        set zx_arh_new to zx_fd_new_names(zx_arh_before, zx_arh_after)
        if zx_arh_new is nothing then
            try
                files.close(zx_arh_handle)
            catch error of Error zx_arh_close_problem
            end
            set zx_arh_result.message to "cannot verify opened file"
            give back zx_arh_result
        end
        set zx_arh_fd_name to ""
        set zx_arh_matches to 0
        for each zx_arh_cand in zx_arh_new
            set zx_arh_cand_path to zx_fd_entry_path(zx_arh_cand)
            set zx_arh_cand_ok to no
            if zx_arh_cand_path is "" then
                break
            end
            try
                if path.same_file(zx_arh_cand_path, zx_arh_real) is yes then
                    set zx_arh_cand_ok to yes
                end
            catch error of Error zx_arh_match_problem
            end
            if zx_arh_cand_ok is yes then
                set zx_arh_matches to zx_arh_matches + 1
                if zx_arh_fd_name is "" then
                    set zx_arh_fd_name to zx_arh_cand
                end
            end
        end
        if zx_arh_matches is not 1 or zx_arh_fd_name is "" then
            try
                files.close(zx_arh_handle)
            catch error of Error zx_arh_close_problem
            end
            set zx_arh_result.message to "cannot verify opened file"
            give back zx_arh_result
        end
        set zx_arh_fd_path to zx_fd_entry_path(zx_arh_fd_name)
        if zx_arh_fd_path is "" or zx_fd_pinned_verify(zx_arh_fd_path, zx_arh_real, zx_arh_status.stat, zx_arh_private) is no then
            try
                files.close(zx_arh_handle)
            catch error of Error zx_arh_close_problem
            end
            set zx_arh_result.message to "path changed before open"
            give back zx_arh_result
        end
        set zx_arh_result.ok to yes
        set zx_arh_result.handle to zx_arh_handle
        set zx_arh_result.fd_path to zx_arh_fd_path
        set zx_arh_result.stat to zx_arh_status.stat
        set zx_arh_result.message to ""
        give back zx_arh_result
    end
    to zx_anchor_close(zx_ac_anchor)
        if is_record(zx_ac_anchor) and zx_get(zx_ac_anchor, "handle", nothing) is not nothing then
            try
                files.close(zx_ac_anchor.handle)
            catch error of Error zx_ac_close_problem
            end
        end
        give back nothing
    end
    to zx_read_anchored_regular(zx_ar_path, zx_ar_limit)
        give back zx_read_anchored_regular_hooked(zx_ar_path, zx_ar_limit, {})
    end
    to zx_read_anchored_regular_hooked(zx_ar_path, zx_ar_limit, zx_ar_hooks)
        // Hard ceiling independent of caller-supplied caps: no legitimate
        // state file or physical line may exceed the stream-line budget, so a
        // huge caller limit can never authorize unbounded line allocation.
        set zx_ar_valid_limit to zx_valid_read_limit(zx_ar_limit)
        if zx_ar_valid_limit is nothing then
            give back {ok: no, text: "", path: zx_ar_path, invalid_limit: yes, message: "invalid read limit"}
        end
        set zx_ar_limit to zx_ar_valid_limit
        set zx_ar_meta to zx_regular_file_status_basic(zx_ar_path)
        if zx_ar_meta.exists is no then
            give back {ok: no, text: "", path: zx_ar_path, missing: yes, message: "file not found: " + zx_ar_path}
        end
        if zx_ar_meta.ok is no then
            give back {ok: no, text: "", path: zx_ar_path, message: zx_ar_meta.message}
        end
        set zx_ar_pre_size to zx_number_or(zx_get(zx_ar_meta.stat, "size", -1), -1)
        if zx_ar_pre_size < 0 then
            give back {ok: no, text: "", path: zx_ar_path, message: "path is not a regular file"}
        end
        if zx_ar_pre_size > zx_ar_limit then
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        set zx_ar_real to ""
        try
            set zx_ar_real to to_text(path.realpath(zx_ar_path))
        catch zx_ar_real_problem
            set zx_ar_real to ""
        end
        if zx_ar_real is "" or zx_ar_real is not zx_ar_path then
            give back {ok: no, text: "", path: zx_ar_path, message: "path changed while opening"}
        end
        set zx_ar_before to zx_fd_names_for_path(zx_ar_real)
        if zx_ar_before is nothing then
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        set zx_ar_pre to zx_regular_file_status(zx_ar_path)
        if zx_ar_pre.ok is no or zx_number_or(zx_get(zx_ar_pre, "stat", {}).size, -1) > zx_ar_limit then
            give back {ok: no, text: "", path: zx_ar_path, message: "path is not a regular file"}
        end
        set zx_ar_handle to nothing
        try
            set zx_ar_handle to files.open_lines(zx_ar_path)
        catch zx_ar_open_problem
            set zx_ar_handle to nothing
        end
        if zx_ar_handle is nothing then
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot read file"}
        end
        set zx_ar_after to zx_fd_names_for_path(zx_ar_real)
        if zx_ar_after is nothing then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        set zx_ar_matches to zx_fd_new_names(zx_ar_before, zx_ar_after)
        if zx_ar_matches is nothing then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        // Only a descriptor that appeared between the two snapshots can be
        // the handle just opened. Ignore pre-existing descriptors that point
        // to the same path and fail closed if the new descriptor is ambiguous.
        if length(zx_ar_matches) is not 1 then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        set zx_ar_fd_path to zx_fd_entry_path(zx_ar_matches[0])
        if zx_ar_fd_path is "" then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot verify opened file"}
        end
        set zx_ar_post_open to zx_regular_file_status_basic(zx_ar_path)
        if zx_ar_post_open.ok is no then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "path changed while opening"}
        end
        set zx_ar_post_size to zx_number_or(zx_get(zx_ar_post_open, "stat", {}).size, -1)
        if zx_ar_post_size > zx_ar_limit then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        set zx_ar_same to no
        try
            if path.same_file(zx_ar_fd_path, zx_ar_path) is yes then
                set zx_ar_same to yes
            end
        catch zx_ar_same_problem
            set zx_ar_same to no
        end
        if zx_ar_same is no then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "path changed while opening"}
        end
        if zx_fd_pinned_verify(zx_ar_fd_path, zx_ar_path, zx_get(zx_ar_pre, "stat", nothing), no) is no then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "path changed while opening"}
        end
        // Reopen through /proc/self/fd/N, which resolves to the already-pinned
        // descriptor inode rather than re-resolving zx_ar_path, so a path swap
        // cannot redirect this read. Keep zx_ar_handle open as the identity
        // anchor while streaming.
        // Post-open hard size recheck on the pinned descriptor immediately
        // before streaming, closing the growth window between the path
        // post-open check and reader construction. /proc/self/fd/N is a
        // symlink to the opened inode, so resolve the descriptor target.
        set zx_ar_pinned_real to ""
        try
            set zx_ar_pinned_real to to_text(path.realpath(zx_ar_fd_path))
        catch zx_ar_pinned_problem
            set zx_ar_pinned_real to ""
        end
        set zx_ar_pinned_status to zx_regular_file_status_basic(zx_ar_pinned_real)
        if zx_ar_pinned_real is not zx_ar_path or zx_ar_pinned_status.exists is no or zx_ar_pinned_status.ok is no then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot read file"}
        end
        set zx_ar_pinned_size to zx_number_or(zx_get(zx_ar_pinned_status.stat, "size", -1), -1)
        if zx_ar_pinned_size < 0 or zx_ar_pinned_size > zx_ar_limit then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, too_large: zx_ar_pinned_size > zx_ar_limit, message: "file is too large"}
        end
        set zx_ar_stream to nothing
        try
            set zx_ar_stream to files.open_lines(zx_ar_fd_path)
        catch zx_ar_stream_problem
            set zx_ar_stream to nothing
        end
        if zx_ar_stream is nothing then
            try
                files.close(zx_ar_handle)
            catch zx_ar_close_problem
            end
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot read file"}
        end
        set zx_ar_lines to []
        set zx_ar_bytes to 0
        set zx_ar_failed to ""
        set zx_ar_keep to yes
        set zx_ar_hook_done to no
        while zx_ar_keep is yes
            if zx_ar_hook_done is no then
                set zx_ar_hook_done to yes
                set zx_ar_hook_text to zx_get(zx_record_or(zx_ar_hooks), "append_before_first_line", "")
                if is_text(zx_ar_hook_text) and zx_ar_hook_text is not "" then
                    try
                        set zx_ar_hook_old to files.read(zx_ar_path)
                        files.write(zx_ar_path, zx_ar_hook_old + zx_ar_hook_text)
                    catch zx_ar_hook_problem
                    end
                end
            end
            set zx_ar_line to nothing
            try
                set zx_ar_line to files.next_line(zx_ar_stream)
            catch zx_ar_next_problem
                set zx_ar_failed to "read"
                set zx_ar_keep to no
            end
            if zx_ar_failed is "" then
                if zx_ar_line is nothing then
                    set zx_ar_keep to no
                else if is_text(zx_ar_line) is no then
                    set zx_ar_failed to "read"
                    set zx_ar_keep to no
                else
                    set zx_ar_line_bytes to zx_byte_length(zx_ar_line)
                    if zx_ar_line_bytes > zx_ar_limit or zx_ar_line_bytes > MAX_STREAM_LINE_BYTES then
                        set zx_ar_failed to "too_large"
                        set zx_ar_keep to no
                    else
                        if length(zx_ar_lines) > 0 then
                            set zx_ar_bytes to zx_ar_bytes + 1
                        end
                        set zx_ar_bytes to zx_ar_bytes + zx_ar_line_bytes
                        if zx_ar_bytes > zx_ar_limit then
                            set zx_ar_failed to "too_large"
                            set zx_ar_keep to no
                        else
                            set zx_ar_lines to push(zx_ar_lines, zx_ar_line)
                        end
                    end
                end
            end
        end
        set zx_ar_post_read to zx_regular_file_status(zx_ar_path)
        set zx_ar_identity_ok to yes
        if zx_ar_post_read.ok is no or zx_number_or(zx_get(zx_ar_post_read, "stat", {}).size, -1) is not zx_ar_pre_size then
            set zx_ar_identity_ok to no
        else if zx_stat_identity_matches(zx_get(zx_ar_pre, "stat", nothing), zx_ar_post_read.stat) is no then
            set zx_ar_identity_ok to no
        end
        if zx_fd_pinned_verify(zx_ar_fd_path, zx_ar_path, zx_get(zx_ar_pre, "stat", nothing), no) is no then
            set zx_ar_identity_ok to no
        end
        try
            if path.same_file(zx_ar_fd_path, zx_ar_path) is no then
                set zx_ar_identity_ok to no
            end
        catch zx_ar_verify_problem
            set zx_ar_identity_ok to no
        end
        try
            files.close(zx_ar_stream)
        catch zx_ar_close_problem
        end
        try
            files.close(zx_ar_handle)
        catch zx_ar_close_problem
        end
        if zx_ar_failed is "too_large" then
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        if zx_ar_failed is not "" then
            give back {ok: no, text: "", path: zx_ar_path, message: "cannot read file"}
        end
        if zx_ar_identity_ok is no then
            give back {ok: no, text: "", path: zx_ar_path, message: "file changed while reading"}
        end
        set zx_ar_text to text.join(zx_ar_lines, "\n")
        if zx_byte_length(zx_ar_text) > zx_ar_limit then
            give back {ok: no, text: "", path: zx_ar_path, too_large: yes, message: "file is too large"}
        end
        give back {ok: yes, text: zx_ar_text, path: zx_ar_path, message: ""}
    end
    to zx_read_bounded_regular_file(zx_rb_path, zx_rb_limit)
        set zx_rb_valid_limit to zx_valid_read_limit(zx_rb_limit)
        if zx_rb_valid_limit is nothing then
            give back {ok: no, text: "", path: "", invalid_limit: yes, message: "invalid read limit"}
        end
        if not is_text(zx_rb_path) or zx_rb_path is "" then
            give back {ok: no, text: "", path: "", invalid_path: yes, message: "file path must be text"}
        end
        set zx_rb_target to zx_resolve_target_path(zx_rb_path)
        if zx_rb_target.ok is no then
            give back {ok: no, text: "", path: zx_get(zx_rb_target, "path", ""), invalid_path: yes, message: zx_rb_target.message}
        end
        if zx_rb_target.exists is no then
            give back {ok: no, text: "", path: zx_rb_target.path, missing: yes, message: "file not found: " + zx_rb_target.path}
        end
        return zx_read_anchored_regular(zx_rb_target.path, zx_rb_valid_limit)
    end

    // ---- Paths, exclusions and shell quoting -----------------------------
    to zx_lock_normalize_raw(zx_lnr_text)
        // Match the line-joined text produced by the bounded line reader so
        // pinned-fd reads and path reads compare identical logical bytes.
        if not is_text(zx_lnr_text) then
            give back ""
        end
        if text.ends_with(zx_lnr_text, "\n") then
            give back text.slice(zx_lnr_text, 0, length(zx_lnr_text) - 1)
        end
        give back zx_lnr_text
    end
    to zx_lock_owner_fields_valid(zx_lof_owner)
        if not is_record(zx_lof_owner) then
            give back no
        end
        set zx_lof_pid to zx_get(zx_lof_owner, "pid", nothing)
        set zx_lof_token to zx_get(zx_lof_owner, "token", nothing)
        set zx_lof_started to zx_get(zx_lof_owner, "started", nothing)
        set zx_lof_created to zx_get(zx_lof_owner, "created", nothing)
        if is_number(zx_lof_pid) is no or is_text(zx_lof_token) is no or is_number(zx_lof_started) is no or is_number(zx_lof_created) is no then
            give back no
        end
        if zx_int_in_range(zx_lof_pid, 1, MAX_SAFE_INTEGER) is nothing then
            give back no
        end
        if zx_int_in_range(zx_lof_started, 0, MAX_SAFE_INTEGER) is nothing then
            give back no
        end
        if zx_int_in_range(zx_lof_created, 0, MAX_SAFE_INTEGER) is nothing then
            give back no
        end
        if zx_sanitize_token(zx_lof_token) is not zx_lof_token then
            give back no
        end
        give back yes
    end
    to zx_lock_read(zx_lr_path)
        set zx_lr_status to zx_regular_file_status_basic(zx_lr_path)
        if zx_lr_status.exists is no then
            give back {ok: no, owner: nothing, raw: "", message: "cannot read lock file"}
        end
        if zx_lr_status.ok is no then
            give back {ok: no, owner: nothing, raw: "", message: zx_lr_status.message}
        end
        if zx_stat_private_for_path(zx_lr_path, zx_lr_status.stat) is no then
            give back {ok: no, owner: nothing, raw: "", message: "lock file permissions are not private"}
        end
        set zx_lr_read to zx_read_bounded_regular_file(zx_lr_path, MAX_LOCK_BYTES)
        if zx_lr_read.ok is no then
            give back {ok: no, owner: nothing, raw: "", message: zx_lr_read.message}
        end
        set zx_lr_raw to zx_lock_normalize_raw(zx_lr_read.text)
        if zx_byte_length(zx_lr_raw) > MAX_LOCK_BYTES then
            give back {ok: no, owner: nothing, raw: "", message: "lock file is too large"}
        end
        set zx_lr_owner to nothing
        try
            set zx_lr_owner to json.parse(text.trim(zx_lr_raw))
        catch zx_lr_problem
            give back {ok: no, owner: nothing, raw: zx_lr_raw, incomplete: yes, message: "lock file is not valid JSON"}
        end
        if not is_record(zx_lr_owner) then
            give back {ok: no, owner: nothing, raw: zx_lr_raw, incomplete: yes, message: "lock payload is not an object"}
        end
        if zx_lock_owner_fields_valid(zx_lr_owner) is no then
            give back {ok: no, owner: nothing, raw: zx_lr_raw, incomplete: yes, message: "lock payload is invalid"}
        end
        give back {ok: yes, owner: zx_lr_owner, raw: zx_lr_raw, incomplete: no, message: ""}
    end
    to zx_lock_now_seconds()
        zx_test_provider_ensure()
        set zx_lns_test_provider to zx_test_os_provider_cache
        if is_record(zx_lns_test_provider) then
            if zx_lns_test_provider.now_num is not nothing then
                give back zx_lns_test_provider.now_num
            end
        end
        set zx_lns_now to 0
        try
            set zx_lns_now to floor(time.now().seconds)
        catch zx_lns_problem
            set zx_lns_now to 0
        end
        if zx_lns_now < 0 then
            set zx_lns_now to 0
        end
        give back zx_lns_now
    end
    to zx_lock_payload(zx_lp_token)
        if zx_sanitize_token(zx_lp_token) is not zx_lp_token then
            give back ""
        end
        set zx_lp_pid to zx_current_pid()
        if zx_lp_pid <= 0 then
            give back ""
        end
        set zx_lp_started to zx_proc_start_time(zx_lp_pid)
        if zx_lp_started is nothing then
            give back ""
        end
        set zx_lp_created to zx_lock_now_seconds()
        give back json.stringify({pid: zx_lp_pid, token: zx_lp_token, started: zx_lp_started, created: zx_lp_created}) + "\n"
    end
    to zx_lock_publish_marker_path(zx_lpmp_path, zx_lpmp_token)
        // Publication marker names encode owner identity in the filename so
        // even a crash-truncated marker can be classified without trusting its
        // payload. The marker is created and verified before the final lock
        // path is published, and removed only after publication completes.
        if not is_text(zx_lpmp_path) or zx_lpmp_path is "" then
            give back ""
        end
        set zx_lpmp_safe to zx_sanitize_token(zx_lpmp_token)
        if zx_lpmp_safe is "" then
            give back ""
        end
        set zx_lpmp_pid to zx_current_pid()
        if zx_lpmp_pid <= 0 then
            give back ""
        end
        set zx_lpmp_started to zx_proc_start_time(zx_lpmp_pid)
        if zx_lpmp_started is nothing then
            give back ""
        end
        set zx_lpmp_hash to hash.sha256(zx_lpmp_safe + ":" + zx_unique_token())
        if zx_lpmp_hash is "" then
            give back ""
        end
        set zx_lpmp_marker to zx_lpmp_path + ".publishing." + to_text(zx_lpmp_pid) + "." + to_text(zx_lpmp_started) + "." + zx_lpmp_hash
        if zx_byte_length(zx_lpmp_marker) > MAX_PATH_LENGTH then
            give back ""
        end
        give back zx_lpmp_marker
    end
    to zx_lock_publish_begin(zx_lpb_path, zx_lpb_token)
        set zx_lpb_marker to zx_lock_publish_marker_path(zx_lpb_path, zx_lpb_token)
        if zx_lpb_marker is "" then
            give back {ok: no, marker: "", token: "", message: "cannot build lock publisher marker"}
        end
        set zx_lpb_payload to zx_lock_payload(zx_lpb_token)
        if zx_lpb_payload is "" then
            give back {ok: no, marker: "", token: zx_lpb_token, message: "cannot build complete lock payload"}
        end
        if zx_create_private_file(zx_lpb_marker, zx_lpb_payload) is no then
            give back {ok: no, marker: "", token: zx_lpb_token, message: "cannot publish lock marker"}
        end
        give back {ok: yes, marker: zx_lpb_marker, token: zx_lpb_token, message: ""}
    end
    to zx_lock_publish_finish(zx_lpf_publish)
        if not is_record(zx_lpf_publish) or zx_get(zx_lpf_publish, "ok", no) is no then
            give back no
        end
        set zx_lpf_marker to zx_get(zx_lpf_publish, "marker", "")
        set zx_lpf_token to zx_get(zx_lpf_publish, "token", "")
        if is_text(zx_lpf_marker) and zx_lpf_marker is not "" and is_text(zx_lpf_token) and zx_lpf_token is not "" then
            zx_lock_compare_remove(zx_lpf_marker, zx_lpf_token)
        end
        give back yes
    end
    to zx_lock_publisher_name_stale(zx_lpns_name, zx_lpns_prefix)
        if not is_text(zx_lpns_name) or not is_text(zx_lpns_prefix) or zx_lpns_prefix is "" then
            give back {match: no, stale: no}
        end
        if text.starts_with(zx_lpns_name, zx_lpns_prefix) is no then
            give back {match: no, stale: no}
        end
        set zx_lpns_suffix to text.slice(zx_lpns_name, length(zx_lpns_prefix), length(zx_lpns_name) - length(zx_lpns_prefix))
        set zx_lpns_parts to text.split(zx_lpns_suffix, ".")
        if length(zx_lpns_parts) is not 3 then
            // Malformed publisher names fail closed as active publication.
            give back {match: yes, stale: no}
        end
        set zx_lpns_pid to zx_int_in_range(zx_lpns_parts[0], 1, MAX_SAFE_INTEGER)
        set zx_lpns_started to zx_int_in_range(zx_lpns_parts[1], 0, MAX_SAFE_INTEGER)
        if zx_lpns_pid is nothing or zx_lpns_started is nothing then
            give back {match: yes, stale: no}
        end
        if length(zx_lpns_parts[2]) is not 64 then
            give back {match: yes, stale: no}
        end
        if zx_pid_alive(zx_lpns_pid) is no then
            give back {match: yes, stale: yes}
        end
        set zx_lpns_current to zx_proc_start_time(zx_lpns_pid)
        if zx_lpns_current is nothing then
            // A live process whose start identity cannot be proven is active.
            give back {match: yes, stale: no}
        end
        if zx_lpns_current is not zx_lpns_started then
            give back {match: yes, stale: yes}
        end
        give back {match: yes, stale: no}
    end
    to zx_lock_publisher_active(zx_lpa_path)
        // True when a live publisher has reserved this lock path via a
        // complete-name publication marker. Incomplete lock files are never
        // reclaimed while an active marker exists, closing the O_EXCL-create
        // to payload-write visibility window. Dead/reused-PID markers are
        // stale and removed; malformed names or unreadable state fail closed.
        if not is_text(zx_lpa_path) or zx_lpa_path is "" then
            give back no
        end
        set zx_lpa_parent_raw to path.parent(zx_lpa_path)
        set zx_lpa_base_raw to path.filename(zx_lpa_path)
        if zx_lpa_parent_raw is nothing or zx_lpa_base_raw is nothing then
            give back no
        end
        set zx_lpa_parent to to_text(zx_lpa_parent_raw)
        set zx_lpa_base to to_text(zx_lpa_base_raw)
        if zx_lpa_parent is "" or zx_lpa_base is "" or zx_lpa_base is "/" then
            give back no
        end
        set zx_lpa_prefix to zx_lpa_base + ".publishing."
        set zx_lpa_list to nothing
        try
            set zx_lpa_list to path.list(zx_lpa_parent)
        catch zx_lpa_list_problem
            give back yes
        end
        if not is_list(zx_lpa_list) then
            give back yes
        end
        if length(zx_lpa_list) > 4096 then
            give back yes
        end
        for each zx_lpa_entry in zx_lpa_list
            set zx_lpa_name to zx_text_or(zx_lpa_entry, "")
            if zx_lpa_name is not "" then
                set zx_lpa_res to zx_lock_publisher_name_stale(zx_lpa_name, zx_lpa_prefix)
                if zx_lpa_res.match is yes then
                    if zx_lpa_res.stale is yes then
                        if text.contains(zx_lpa_name, "/") is no and zx_text_has_control(zx_lpa_name) is no then
                            zx_remove_quiet(zx_lpa_parent + "/" + zx_lpa_name)
                        end
                    else
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to zx_lock_owner_stale_eval(zx_lose_owner, zx_lose_alive, zx_lose_current_start)
        if not is_record(zx_lose_owner) then
            give back no
        end
        set zx_lose_pid to zx_int_value(zx_get(zx_lose_owner, "pid", 0))
        if zx_lose_pid is nothing or zx_lose_pid <= 0 then
            give back no
        end
        if zx_lose_alive is no then
            give back yes
        end
        // A live PID is never reclaimed by wall-clock age or lease expiry:
        // clock jumps and slow operations must not let two writers overlap.
        set zx_lose_started to zx_int_in_range(zx_get(zx_lose_owner, "started", nothing), 0, MAX_SAFE_INTEGER)
        set zx_lose_current to zx_int_in_range(zx_lose_current_start, 0, MAX_SAFE_INTEGER)
        if zx_lose_started is nothing or zx_lose_current is nothing then
            // Cannot prove identity of a live owner: fail closed.
            give back no
        end
        if zx_lose_current is not zx_lose_started then
            // The PID was reused by a different process.
            give back yes
        end
        give back no
    end
    to zx_lock_owner_stale(zx_los_owner)
        if not is_record(zx_los_owner) then
            give back no
        end
        set zx_los_pid to zx_int_value(zx_get(zx_los_owner, "pid", 0))
        if zx_los_pid is nothing or zx_los_pid <= 0 then
            give back no
        end
        if zx_pid_alive(zx_los_pid) is no then
            give back yes
        end
        set zx_los_current to zx_proc_start_time(zx_los_pid)
        give back zx_lock_owner_stale_eval(zx_los_owner, yes, zx_los_current)
    end
    to zx_lock_is_stale(zx_lis_path)
        set zx_lis_read to zx_lock_read(zx_lis_path)
        if zx_lis_read.ok is no then
            // Empty or crash-truncated locks are recoverable stale state only
            // when no live publisher marker is reserving the path; an active
            // O_EXCL-before-write window is never reclaimed. Unreadable or
            // oversized paths still fail closed.
            if zx_get(zx_lis_read, "incomplete", no) is yes then
                if zx_lock_publisher_active(zx_lis_path) is yes then
                    give back no
                end
                give back yes
            end
            give back no
        end
        give back zx_lock_owner_stale(zx_lis_read.owner)
    end
    to zx_claim_create(zx_cc_path, zx_cc_token)
        if not is_text(zx_cc_path) or zx_cc_path is "" then
            give back {ok: no, message: "claim path is invalid"}
        end
        if zx_private_state_path_trusted(zx_cc_path) is no then
            give back {ok: no, message: "claim path is not in a private state directory"}
        end
        set zx_cc_payload to zx_lock_payload(zx_cc_token)
        if zx_cc_payload is "" then
            give back {ok: no, message: "cannot build complete claim payload"}
        end
        set zx_cc_publish to zx_lock_publish_begin(zx_cc_path, zx_cc_token)
        if zx_cc_publish.ok is no then
            give back {ok: no, message: zx_cc_publish.message}
        end
        set zx_cc_created to no
        if zx_create_private_file(zx_cc_path, zx_cc_payload) is yes then
            set zx_cc_created to yes
        end
        zx_lock_publish_finish(zx_cc_publish)
        if zx_cc_created is yes then
            set zx_cc_meta to zx_lstat_basic(zx_cc_path)
            if zx_cc_meta is nothing or zx_stat_private_for_path(zx_cc_path, zx_cc_meta) is no then
                zx_remove_quiet(zx_cc_path)
                give back {ok: no, message: "claim file permissions are not private"}
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "claim already exists"}
    end
    to zx_lock_restore_detached_hooked(zx_lrd_claim, zx_lrd_live, zx_lrd_hooks)
        if not is_text(zx_lrd_claim) or zx_lrd_claim is "" or not is_text(zx_lrd_live) or zx_lrd_live is "" then
            give back no
        end
        if zx_byte_length(zx_lrd_claim) > MAX_PATH_LENGTH or zx_byte_length(zx_lrd_live) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_private_state_path_trusted(zx_lrd_claim) is no then
            give back no
        end
        if zx_private_state_path_trusted(zx_lrd_live) is no then
            give back no
        end
        if zx_lstat_basic(zx_lrd_claim) is nothing then
            give back no
        end
        if zx_lstat_basic(zx_lrd_live) is not nothing then
            give back no
        end
        // Recover the detached bytes through an exclusive create at the live
        // path. Unlike rename(2), O_CREAT|O_EXCL can never replace a live file
        // that raced in after the check. The unique tombstone is kept if the
        // live path was claimed concurrently.
        set zx_lrd_read to zx_read_bounded_regular_file(zx_lrd_claim, MAX_LOCK_BYTES)
        if zx_lrd_read.ok is no or zx_byte_length(zx_lrd_read.text) > MAX_LOCK_BYTES then
            give back no
        end
        set zx_lrd_hook to zx_get(zx_lrd_hooks, "replace_before_restore_create", "")
        if is_text(zx_lrd_hook) and zx_lrd_hook is not "" then
            try
                files.write(zx_lrd_live, zx_lrd_hook)
            catch zx_lrd_hook_problem
            end
        end
        if zx_create_private_file(zx_lrd_live, zx_lrd_read.text) is no then
            give back no
        end
        zx_remove_exact_private_text_limited(zx_lrd_claim, zx_lrd_read.text, MAX_LOCK_BYTES)
        give back yes
    end
    to zx_lock_restore_detached(zx_lrd_claim, zx_lrd_live)
        give back zx_lock_restore_detached_hooked(zx_lrd_claim, zx_lrd_live, {})
    end
    to zx_lock_raw_is_stale(zx_lris_raw)
        set zx_lris_parsed to zx_lock_parse_raw(zx_lris_raw)
        if zx_get(zx_lris_parsed, "incomplete", no) is yes then
            give back yes
        end
        if zx_lris_parsed.ok is yes and zx_lock_owner_stale(zx_lris_parsed.owner) is yes then
            give back yes
        end
        give back no
    end
    to zx_reap_stale_claim(zx_rsc_path)
        set zx_rsc_anchor to zx_lock_raw_anchor_open(zx_rsc_path)
        if zx_rsc_anchor.ok is no then
            give back no
        end
        set zx_rsc_raw_stale to zx_lock_raw_is_stale(zx_rsc_anchor.raw)
        if zx_rsc_raw_stale is yes then
            set zx_rsc_parsed to zx_lock_parse_raw(zx_rsc_anchor.raw)
            if zx_get(zx_rsc_parsed, "incomplete", no) is yes and zx_lock_publisher_active(zx_rsc_path) is yes then
                set zx_rsc_raw_stale to no
            end
        end
        if zx_rsc_raw_stale is no then
            try
                files.close(zx_rsc_anchor.handle)
            catch zx_rsc_close_problem
            end
            give back no
        end
        set zx_rsc_tomb to zx_rsc_path + ".reap." + hash.sha256(zx_unique_token())
        set zx_rsc_renamed to no
        try
            files.rename(zx_rsc_path, zx_rsc_tomb)
            set zx_rsc_renamed to yes
        catch zx_rsc_problem
            set zx_rsc_renamed to no
        end
        if zx_rsc_renamed is no then
            try
                files.close(zx_rsc_anchor.handle)
            catch zx_rsc_close_problem
            end
            give back no
        end
        // The detached entry is ours only when it is the exact inode opened
        // above, still carries the same raw bytes, and is still stale.
        set zx_rsc_ours to no
        try
            if path.same_file(zx_rsc_anchor.fd_path, zx_rsc_tomb) is yes then
                set zx_rsc_tomb_read to zx_lock_read(zx_rsc_tomb)
                if zx_get(zx_rsc_tomb_read, "raw", "") is zx_rsc_anchor.raw and zx_lock_raw_is_stale(zx_rsc_anchor.raw) is yes then
                    set zx_rsc_ours to yes
                end
            end
        catch zx_rsc_verify_problem
            set zx_rsc_ours to no
        end
        if zx_rsc_ours is yes then
            zx_remove_quiet(zx_rsc_tomb)
            try
                files.close(zx_rsc_anchor.handle)
            catch zx_rsc_close_problem
            end
            give back yes
        end
        // A fresher claim raced into the path: restore the exact inode when
        // possible and otherwise preserve it under its unique tomb name.
        zx_lock_restore_detached(zx_rsc_tomb, zx_rsc_path)
        try
            files.close(zx_rsc_anchor.handle)
        catch zx_rsc_close_problem
        end
        give back no
    end
    to zx_lock_parse_raw(zx_lpr_raw)
        if not is_text(zx_lpr_raw) then
            give back {ok: no, owner: nothing, raw: "", message: "lock file is not text"}
        end
        if zx_byte_length(zx_lpr_raw) > MAX_LOCK_BYTES then
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, message: "lock file is too large"}
        end
        set zx_lpr_owner to nothing
        try
            set zx_lpr_owner to json.parse(text.trim(zx_lpr_raw))
        catch zx_lpr_problem
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, incomplete: yes, message: "lock file is not valid JSON"}
        end
        if not is_record(zx_lpr_owner) then
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, incomplete: yes, message: "lock payload is not an object"}
        end
        if zx_lock_owner_fields_valid(zx_lpr_owner) is no then
            give back {ok: no, owner: nothing, raw: zx_lpr_raw, incomplete: yes, message: "lock payload is invalid"}
        end
        give back {ok: yes, owner: zx_lpr_owner, raw: zx_lpr_raw, incomplete: no, message: ""}
    end
    to zx_fd_scan_names_bounded(zx_fsn_root)
        // Descriptor discovery is bounded so a descriptor flood cannot force
        // unbounded listing/readlink work; overflow fails closed.
        set zx_fsn_out to []
        if not is_text(zx_fsn_root) or zx_fsn_root is "" then
            give back nothing
        end
        set zx_fsn_list to nothing
        try
            set zx_fsn_list to path.list(zx_fsn_root)
        catch zx_fsn_problem
            give back nothing
        end
        if not is_list(zx_fsn_list) then
            give back nothing
        end
        if length(zx_fsn_list) > MAX_FD_SCAN_ENTRIES then
            give back nothing
        end
        for each zx_fsn_entry in zx_fsn_list
            set zx_fsn_name to zx_text_or(zx_fsn_entry, "")
            if zx_fsn_name is "" or zx_strict_decimal_integer_text(zx_fsn_name) is no or text.contains(zx_fsn_name, "/") or zx_text_has_control(zx_fsn_name) then
                give back nothing
            end
            set zx_fsn_out to push(zx_fsn_out, zx_fsn_name)
        end
        give back zx_fsn_out
    end
    to zx_fd_names_for_path(zx_fnp_path)
        // Return the decimal names of currently open descriptors whose
        // /proc/self/fd link resolves to the exact path. The directory
        // descriptor used to list /proc/self/fd points at the proc directory,
        // so it is naturally excluded and fd-number reuse cannot confuse the
        // comparison before/after opening a file.
        set zx_fnp_out to []
        set zx_fnp_root to zx_fd_root()
        if zx_fnp_root is "" then
            give back nothing
        end
        set zx_fnp_names to zx_fd_scan_names_bounded(zx_fnp_root)
        if zx_fnp_names is nothing then
            give back nothing
        end
        for each zx_fnp_name in zx_fnp_names
            set zx_fnp_link to ""
            try
                set zx_fnp_link to to_text(path.readlink(zx_fnp_root + "/" + zx_fnp_name))
            catch zx_fnp_link_problem
                set zx_fnp_link to ""
            end
            if zx_fnp_link is zx_fnp_path then
                set zx_fnp_out to push(zx_fnp_out, zx_fnp_name)
            end
        end
        if length(zx_fnp_out) > MAX_FD_SCAN_ENTRIES then
            give back nothing
        end
        give back zx_fnp_out
    end
    to zx_fd_new_names(before, after)
        // Linear set-difference over bounded descriptor-name snapshots. The
        // joined set avoids the previous after x before nested scan.
        if not is_list(before) or not is_list(after) then
            give back nothing
        end
        if length(before) > MAX_FD_SCAN_ENTRIES or length(after) > MAX_FD_SCAN_ENTRIES then
            give back nothing
        end
        set zx_fdn_before_text to "\n" + text.join(before, "\n") + "\n"
        set zx_fdn_out to []
        for each zx_fdn_name in after
            if not is_text(zx_fdn_name) or zx_fdn_name is "" or zx_strict_decimal_integer_text(zx_fdn_name) is no or text.contains(zx_fdn_name, "/") or zx_text_has_control(zx_fdn_name) then
                give back nothing
            end
            if text.contains(zx_fdn_before_text, "\n" + zx_fdn_name + "\n") is no then
                set zx_fdn_out to push(zx_fdn_out, zx_fdn_name)
            end
        end
        give back zx_fdn_out
    end
    to zx_lock_raw_anchor_open(zx_lrao_path)
        // Open and pin the lock inode through /proc/self/fd so ownership checks,
        // renames and removals refer to one descriptor identity instead of a
        // path that can be replaced between unrelated syscalls. The pinned
        // descriptor is verified against the pre-open metadata and read through
        // a bounded streaming loop before any parsing occurs.
        set zx_lrao_result to {ok: no, handle: nothing, fd_path: "", raw: "", message: "cannot anchor lock file"}
        if not is_text(zx_lrao_path) or zx_lrao_path is "" then
            set zx_lrao_result.message to "lock path is invalid"
            give back zx_lrao_result
        end
        set zx_lrao_status to zx_regular_file_status(zx_lrao_path)
        if zx_lrao_status.exists is no or zx_lrao_status.ok is no then
            set zx_lrao_result.message to zx_text_or(zx_get(zx_lrao_status, "message", ""), "lock file is not a regular file")
            give back zx_lrao_result
        end
        set zx_lrao_size to zx_number_or(zx_get(zx_lrao_status, "stat", {}).size, -1)
        if zx_lrao_size < 0 or zx_lrao_size > MAX_LOCK_BYTES then
            set zx_lrao_result.message to "lock file is not a bounded regular file"
            give back zx_lrao_result
        end
        if zx_stat_private_for_path(zx_lrao_path, zx_lrao_status.stat) is no then
            set zx_lrao_result.message to "lock file permissions are not private"
            give back zx_lrao_result
        end
        set zx_lrao_real to ""
        try
            set zx_lrao_real to to_text(path.realpath(zx_lrao_path))
        catch zx_lrao_real_problem
            set zx_lrao_real to ""
        end
        if zx_lrao_real is "" or zx_lrao_real is not zx_lrao_path then
            set zx_lrao_result.message to "lock path changed before open"
            give back zx_lrao_result
        end
        set zx_lrao_before to zx_fd_names_for_path(zx_lrao_real)
        if zx_lrao_before is nothing then
            set zx_lrao_result.message to "cannot verify opened lock file"
            give back zx_lrao_result
        end
        set zx_lrao_handle to nothing
        try
            set zx_lrao_handle to files.open_lines(zx_lrao_path)
        catch zx_lrao_open_problem
            set zx_lrao_handle to nothing
        end
        if zx_lrao_handle is nothing then
            set zx_lrao_result.message to "cannot open lock file"
            give back zx_lrao_result
        end
        set zx_lrao_after to zx_fd_names_for_path(zx_lrao_real)
        if zx_lrao_after is nothing then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "cannot verify opened lock file"
            give back zx_lrao_result
        end
        set zx_lrao_new to zx_fd_new_names(zx_lrao_before, zx_lrao_after)
        if zx_lrao_new is nothing then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "cannot verify opened lock file"
            give back zx_lrao_result
        end
        set zx_lrao_fd_name to ""
        set zx_lrao_matches to 0
        for each zx_lrao_cand_name in zx_lrao_new
            set zx_lrao_cand_path to zx_fd_entry_path(zx_lrao_cand_name)
            set zx_lrao_cand_match to no
            if zx_lrao_cand_path is "" then
                break
            end
            try
                if path.same_file(zx_lrao_cand_path, zx_lrao_real) is yes then
                    set zx_lrao_cand_match to yes
                end
            catch zx_lrao_match_problem
            end
            if zx_lrao_cand_match is yes then
                set zx_lrao_matches to zx_lrao_matches + 1
                if zx_lrao_fd_name is "" then
                    set zx_lrao_fd_name to zx_lrao_cand_name
                end
            end
        end
        if zx_lrao_matches is not 1 or zx_lrao_fd_name is "" then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "cannot verify opened lock file"
            give back zx_lrao_result
        end
        set zx_lrao_fd_path to zx_fd_entry_path(zx_lrao_fd_name)
        if zx_lrao_fd_path is "" or zx_fd_pinned_verify(zx_lrao_fd_path, zx_lrao_real, zx_lrao_status.stat, yes) is no then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "lock path changed before open"
            give back zx_lrao_result
        end
        set zx_lrao_stream to nothing
        try
            set zx_lrao_stream to files.open_lines(zx_lrao_fd_path)
        catch zx_lrao_stream_problem
            set zx_lrao_stream to nothing
        end
        if zx_lrao_stream is nothing then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "cannot read lock file"
            give back zx_lrao_result
        end
        set zx_lrao_lines to []
        set zx_lrao_bytes to 0
        set zx_lrao_failed to ""
        set zx_lrao_keep to yes
        while zx_lrao_keep is yes
            set zx_lrao_line to nothing
            try
                set zx_lrao_line to files.next_line(zx_lrao_stream)
            catch zx_lrao_read_problem
                set zx_lrao_failed to "read"
                set zx_lrao_keep to no
            end
            if zx_lrao_failed is "" then
                if zx_lrao_line is nothing then
                    set zx_lrao_keep to no
                else if is_text(zx_lrao_line) is no then
                    set zx_lrao_failed to "read"
                    set zx_lrao_keep to no
                else
                    set zx_lrao_line_bytes to zx_byte_length(zx_lrao_line)
                    if zx_lrao_line_bytes > MAX_LOCK_BYTES or zx_lrao_line_bytes > MAX_STREAM_LINE_BYTES then
                        set zx_lrao_failed to "too_large"
                        set zx_lrao_keep to no
                    else
                        if length(zx_lrao_lines) > 0 then
                            set zx_lrao_bytes to zx_lrao_bytes + 1
                        end
                        set zx_lrao_bytes to zx_lrao_bytes + zx_lrao_line_bytes
                        if zx_lrao_bytes > MAX_LOCK_BYTES then
                            set zx_lrao_failed to "too_large"
                            set zx_lrao_keep to no
                        else
                            set zx_lrao_lines to push(zx_lrao_lines, zx_lrao_line)
                        end
                    end
                end
            end
        end
        try
            files.close(zx_lrao_stream)
        catch zx_lrao_stream_close_problem
        end
        if zx_lrao_failed is not "" then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            if zx_lrao_failed is "too_large" then
                set zx_lrao_result.message to "lock file is too large"
            else
                set zx_lrao_result.message to "cannot read lock file"
            end
            give back zx_lrao_result
        end
        set zx_lrao_raw to zx_lock_normalize_raw(text.join(zx_lrao_lines, "\n"))
        if zx_byte_length(zx_lrao_raw) > MAX_LOCK_BYTES then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "lock file is too large"
            give back zx_lrao_result
        end
        if zx_fd_pinned_verify(zx_lrao_fd_path, zx_lrao_real, zx_lrao_status.stat, yes) is no then
            try
                files.close(zx_lrao_handle)
            catch zx_lrao_close_problem
            end
            set zx_lrao_result.message to "lock file changed while reading"
            give back zx_lrao_result
        end
        set zx_lrao_result.ok to yes
        set zx_lrao_result.handle to zx_lrao_handle
        set zx_lrao_result.fd_path to zx_lrao_fd_path
        set zx_lrao_result.raw to zx_lrao_raw
        set zx_lrao_result.message to ""
        give back zx_lrao_result
    end
    to zx_lock_anchor_open(zx_lao_path)
        set zx_lao_anchor to zx_lock_raw_anchor_open(zx_lao_path)
        if zx_lao_anchor.ok is no then
            give back {ok: no, handle: nothing, fd_path: zx_get(zx_lao_anchor, "fd_path", ""), raw: zx_get(zx_lao_anchor, "raw", ""), owner: nothing, incomplete: no, message: zx_get(zx_lao_anchor, "message", "cannot anchor lock file")}
        end
        set zx_lao_parsed to zx_lock_parse_raw(zx_lao_anchor.raw)
        if zx_lao_parsed.ok is no then
            try
                files.close(zx_lao_anchor.handle)
            catch zx_lao_close_problem
            end
            give back {ok: no, handle: nothing, fd_path: zx_lao_anchor.fd_path, raw: zx_lao_anchor.raw, owner: nothing, incomplete: zx_get(zx_lao_parsed, "incomplete", no), message: zx_lao_parsed.message}
        end
        give back {ok: yes, handle: zx_lao_anchor.handle, fd_path: zx_lao_anchor.fd_path, raw: zx_lao_anchor.raw, owner: zx_lao_parsed.owner, incomplete: no, message: ""}
    end
    to zx_lock_compare_remove(zx_lcr_path, zx_lcr_token)
        if not is_text(zx_lcr_path) or zx_lcr_path is "" or not is_text(zx_lcr_token) or zx_lcr_token is "" then
            give back no
        end
        set zx_lcr_anchor to zx_lock_anchor_open(zx_lcr_path)
        if zx_lcr_anchor.ok is no then
            give back no
        end
        if zx_get(zx_lcr_anchor.owner, "token", "") is not zx_lcr_token then
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back no
        end
        // Revalidate that the live path still resolves to the pinned inode and
        // unchanged bytes before detaching it.
        set zx_lcr_still_ours to no
        try
            if path.same_file(zx_lcr_anchor.fd_path, zx_lcr_path) is yes then
                set zx_lcr_current to zx_lock_read(zx_lcr_path)
                if zx_lcr_current.ok is yes and zx_get(zx_lcr_current, "raw", "") is zx_lcr_anchor.raw and zx_get(zx_lcr_current.owner, "token", "") is zx_lcr_token then
                    set zx_lcr_still_ours to yes
                end
            end
        catch zx_lcr_recheck_problem
            set zx_lcr_still_ours to no
        end
        if zx_lcr_still_ours is no then
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back no
        end
        set zx_lcr_claim to zx_lcr_path + ".release." + hash.sha256(zx_lcr_token + ":" + zx_unique_token())
        set zx_lcr_renamed to no
        try
            files.rename(zx_lcr_path, zx_lcr_claim)
            set zx_lcr_renamed to yes
        catch zx_lcr_rename_problem
            set zx_lcr_renamed to no
        end
        if zx_lcr_renamed is no then
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back no
        end
        // Post-rename identity check: delete only the exact pinned inode with
        // unchanged owner bytes. A raced replacement is restored/preserved.
        set zx_lcr_ours to no
        try
            if path.same_file(zx_lcr_anchor.fd_path, zx_lcr_claim) is yes then
                set zx_lcr_claim_read to zx_lock_read(zx_lcr_claim)
                if zx_lcr_claim_read.ok is yes and zx_get(zx_lcr_claim_read, "raw", "") is zx_lcr_anchor.raw and zx_get(zx_lcr_claim_read.owner, "token", "") is zx_lcr_token then
                    set zx_lcr_ours to yes
                end
            end
        catch zx_lcr_verify_problem
            set zx_lcr_ours to no
        end
        if zx_lcr_ours is yes then
            zx_remove_quiet(zx_lcr_claim)
            try
                files.close(zx_lcr_anchor.handle)
            catch zx_lcr_close_problem
            end
            give back yes
        end
        zx_lock_restore_detached(zx_lcr_claim, zx_lcr_path)
        try
            files.close(zx_lcr_anchor.handle)
        catch zx_lcr_close_problem
        end
        give back no
    end
    to zx_lock_gate_path(zx_lgp_path)
        give back zx_lgp_path + ".releasing"
    end
    to zx_lock_gate_acquire(zx_lga_path, zx_lga_token)
        set zx_lga_gate to zx_lock_gate_path(zx_lga_path)
        if zx_private_state_path_trusted(zx_lga_gate) is no then
            give back {ok: no, path: zx_lga_gate, token: ""}
        end
        set zx_lga_try to 0
        while zx_lga_try < LOCK_ATTEMPTS
            set zx_lga_claim to zx_claim_create(zx_lga_gate, zx_lga_token)
            if zx_lga_claim.ok is yes then
                give back {ok: yes, path: zx_lga_gate, token: zx_lga_token}
            end
            if zx_lstat_basic(zx_lga_gate) is not nothing then
                if zx_reap_stale_claim(zx_lga_gate) is yes then
                    set zx_lga_claim to zx_claim_create(zx_lga_gate, zx_lga_token)
                    if zx_lga_claim.ok is yes then
                        give back {ok: yes, path: zx_lga_gate, token: zx_lga_token}
                    end
                end
            end
            set zx_lga_try to zx_lga_try + 1
            if zx_lga_try < LOCK_ATTEMPTS then
                time.sleep(LOCK_SLEEP_SECONDS)
            end
        end
        give back {ok: no, path: zx_lga_gate, token: ""}
    end
    to zx_lock_gate_release(zx_lgr_gate)
        if not is_record(zx_lgr_gate) or zx_get(zx_lgr_gate, "ok", no) is no then
            give back nothing
        end
        set zx_lgr_path to zx_get(zx_lgr_gate, "path", "")
        set zx_lgr_token to zx_sanitize_token(zx_get(zx_lgr_gate, "token", ""))
        if not is_text(zx_lgr_path) or zx_lgr_path is "" or zx_lgr_token is "" then
            give back nothing
        end
        zx_lock_compare_remove(zx_lgr_path, zx_lgr_token)
        give back nothing
    end
    to zx_lock_gate_wait_clear(zx_lgw_path)
        set zx_lgw_gate to zx_lock_gate_path(zx_lgw_path)
        if zx_lstat_basic(zx_lgw_gate) is nothing then
            give back yes
        end
        if zx_reap_stale_claim(zx_lgw_gate) is yes then
            give back yes
        end
        give back no
    end
    to zx_test_lock_hooks_if(zx_tlh_hooks, zx_tlh_active)
        if zx_tlh_active is no then
            give back {}
        end
        if not is_record(zx_tlh_hooks) then
            give back {}
        end
        give back zx_tlh_hooks
    end
    to zx_test_lock_hooks(zx_tlh_hooks)
        // Race hooks are explicit arguments only; production passes none.
        give back zx_test_lock_hooks_if(zx_tlh_hooks, yes)
    end
    to zx_acquire_lock_hooked(zx_al_path, zx_al_token, zx_al_hooks)
        set zx_al_hooks to zx_test_lock_hooks(zx_al_hooks)
        if not is_text(zx_al_path) or zx_al_path is "" then
            give back {ok: no, path: "", token: "", message: "lock path is required"}
        end
        if zx_private_state_path_trusted(zx_al_path) is no then
            give back {ok: no, path: zx_al_path, token: "", message: "lock path is not in a private state directory"}
        end
        set zx_al_safe_token to zx_sanitize_token(zx_al_token)
        if zx_al_safe_token is "" then
            set zx_al_safe_token to zx_unique_token()
        end
        set zx_al_try to 0
        while zx_al_try < LOCK_ATTEMPTS
            if zx_lock_gate_wait_clear(zx_al_path) is yes then
                set zx_al_stat to zx_lstat_basic(zx_al_path)
                if zx_al_stat is nothing then
                    set zx_al_payload to zx_lock_payload(zx_al_safe_token)
                    if zx_al_payload is "" then
                        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "cannot build complete lock payload"}
                    end
                    set zx_al_hook_before_create to zx_get(zx_al_hooks, "replace_before_lock_create", "")
                    if is_text(zx_al_hook_before_create) and zx_al_hook_before_create is not "" then
                        try
                            files.write(zx_al_path, zx_al_hook_before_create)
                        catch zx_al_hook_before_create_problem
                        end
                    end
                    set zx_al_publish to zx_lock_publish_begin(zx_al_path, zx_al_safe_token)
                    if zx_al_publish.ok is no then
                        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: zx_al_publish.message}
                    end
                    set zx_al_created to no
                    if zx_create_private_file(zx_al_path, zx_al_payload) is yes then
                        set zx_al_created to yes
                    end
                    zx_lock_publish_finish(zx_al_publish)
                    if zx_al_created is yes then
                        set zx_al_hook_after_create to zx_get(zx_al_hooks, "replace_after_lock_create", "")
                        if is_text(zx_al_hook_after_create) and zx_al_hook_after_create is not "" then
                            try
                                files.write(zx_al_path, zx_al_hook_after_create)
                            catch zx_al_hook_after_create_problem
                            end
                        end
                        // Verify our exclusive creation still contains our token
                        // before ever deleting it; a raced replacement is never
                        // removed blindly.
                        set zx_al_anchor to zx_lock_anchor_open(zx_al_path)
                        set zx_al_verify to {ok: no, owner: nothing, raw: "", message: "cannot verify lock file"}
                        if zx_al_anchor.ok is yes then
                            set zx_al_verify to zx_lock_parse_raw(zx_al_anchor.raw)
                            try
                                files.close(zx_al_anchor.handle)
                            catch zx_al_close_problem
                            end
                        end
                        if zx_al_verify.ok is yes and zx_get(zx_al_verify.owner, "token", "") is zx_al_safe_token then
                            set zx_al_meta to zx_lstat_basic(zx_al_path)
                            if zx_al_meta is nothing or zx_stat_private_for_path(zx_al_path, zx_al_meta) is no then
                                zx_lock_compare_remove(zx_al_path, zx_al_safe_token)
                                give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock file permissions are not private"}
                            end
                            give back {ok: yes, path: zx_al_path, token: zx_al_safe_token, message: ""}
                        end
                        // Only remove the path if it still carries our token.
                        if zx_al_verify.ok is yes and zx_get(zx_al_verify.owner, "token", "") is not zx_al_safe_token then
                            give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock path was replaced while acquiring"}
                        end
                        zx_lock_compare_remove(zx_al_path, zx_al_safe_token)
                        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "cannot verify lock file"}
                    end
                    set zx_al_stat to zx_lstat_basic(zx_al_path)
                    if zx_al_stat is nothing then
                        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "cannot create lock file"}
                    end
                end
                if zx_get(zx_al_stat, "kind", "") is not "file" or zx_get(zx_al_stat, "is_symlink", no) is yes then
                    give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock path is not a regular file"}
                end
                if zx_stat_private_for_path(zx_al_path, zx_al_stat) is no then
                    give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "lock file permissions are not private"}
                end
                set zx_al_read to zx_lock_read(zx_al_path)
                set zx_al_reclaimable to no
                if zx_al_read.ok is yes and zx_lock_owner_stale(zx_al_read.owner) is yes then
                    set zx_al_reclaimable to yes
                end
                if zx_get(zx_al_read, "incomplete", no) is yes then
                    if zx_lock_publisher_active(zx_al_path) is no then
                        set zx_al_reclaimable to yes
                    end
                end
                if zx_al_reclaimable is yes then
                    // Deterministic per-payload claim prevents two processes from
                    // stealing the same stale lock or clobbering a fresh lock.
                    set zx_al_hook_claim to zx_get(zx_al_hooks, "replace_before_claim", "")
                    if is_text(zx_al_hook_claim) and zx_al_hook_claim is not "" then
                        try
                            files.write(zx_al_path, zx_al_hook_claim)
                        catch zx_al_hook_problem
                        end
                    end
                    set zx_al_claim to zx_al_path + ".stale." + hash.sha256(zx_al_read.raw)
                    set zx_al_claim_token to zx_effective_token("claim-" + zx_al_safe_token)
                    set zx_al_claimed to no
                    set zx_al_claim_attempt to zx_claim_create(zx_al_claim, zx_al_claim_token)
                    if zx_al_claim_attempt.ok is yes then
                        set zx_al_claimed to yes
                    else if zx_lstat_basic(zx_al_claim) is not nothing then
                        if zx_reap_stale_claim(zx_al_claim) is yes then
                            set zx_al_claim_attempt to zx_claim_create(zx_al_claim, zx_al_claim_token)
                            if zx_al_claim_attempt.ok is yes then
                                set zx_al_claimed to yes
                            end
                        end
                    end
                    if zx_al_claimed is yes then
                        set zx_al_recheck to zx_lock_read(zx_al_path)
                        set zx_al_recheck_stale to no
                        if zx_al_recheck.ok is yes and zx_lock_owner_stale(zx_al_recheck.owner) is yes then
                            set zx_al_recheck_stale to yes
                        end
                        if zx_get(zx_al_recheck, "incomplete", no) is yes then
                            if zx_lock_publisher_active(zx_al_path) is no then
                                set zx_al_recheck_stale to yes
                            end
                        end
                        set zx_al_removed to no
                        if zx_al_recheck_stale is yes and zx_get(zx_al_recheck, "raw", "") is zx_al_read.raw then
                            set zx_al_hook_anchor to zx_get(zx_al_hooks, "replace_before_stale_anchor", "")
                            if is_text(zx_al_hook_anchor) and zx_al_hook_anchor is not "" then
                                try
                                    files.write(zx_al_path, zx_al_hook_anchor)
                                catch zx_al_hook_anchor_problem
                                end
                            end
                            set zx_al_stale_anchor to zx_lock_raw_anchor_open(zx_al_path)
                            set zx_al_steal_ready to no
                            if zx_al_stale_anchor.ok is yes then
                                if zx_get(zx_al_stale_anchor, "raw", "") is zx_al_read.raw then
                                    set zx_al_hook_steal to zx_get(zx_al_hooks, "replace_before_steal_rename", "")
                                    if is_text(zx_al_hook_steal) and zx_al_hook_steal is not "" then
                                        try
                                            files.write(zx_al_path, zx_al_hook_steal)
                                        catch zx_al_hook_steal_problem
                                        end
                                    end
                                    try
                                        if zx_lock_publisher_active(zx_al_path) is no and path.same_file(zx_al_stale_anchor.fd_path, zx_al_path) is yes and zx_get(zx_al_stale_anchor, "raw", "") is zx_al_read.raw then
                                            set zx_al_steal_ready to yes
                                        end
                                    catch zx_al_steal_check_problem
                                        set zx_al_steal_ready to no
                                    end
                                    if zx_al_steal_ready is yes then
                                        set zx_al_tomb to zx_al_path + ".steal." + hash.sha256(zx_al_safe_token + ":" + zx_unique_token())
                                        set zx_al_renamed to no
                                        try
                                            files.rename(zx_al_path, zx_al_tomb)
                                            set zx_al_renamed to yes
                                        catch zx_al_delete_problem
                                            set zx_al_renamed to no
                                        end
                                        if zx_al_renamed is yes then
                                            set zx_al_tomb_ours to no
                                            try
                                                if path.same_file(zx_al_stale_anchor.fd_path, zx_al_tomb) is yes then
                                                    set zx_al_tomb_read to zx_lock_read(zx_al_tomb)
                                                    if zx_get(zx_al_tomb_read, "raw", "") is zx_al_read.raw then
                                                        set zx_al_tomb_ours to yes
                                                    end
                                                end
                                            catch zx_al_tomb_check_problem
                                                set zx_al_tomb_ours to no
                                            end
                                            if zx_al_tomb_ours is yes then
                                                zx_remove_quiet(zx_al_tomb)
                                                set zx_al_removed to yes
                                            else
                                                // A fresh replacement was detached: restore it
                                                // without ever clobbering a live path.
                                                zx_lock_restore_detached(zx_al_tomb, zx_al_path)
                                                set zx_al_removed to no
                                            end
                                        end
                                    end
                                end
                                try
                                    files.close(zx_al_stale_anchor.handle)
                                catch zx_al_stale_close_problem
                                end
                            end
                            if zx_al_steal_ready is no then
                                set zx_al_try to LOCK_ATTEMPTS
                            end
                            zx_lock_compare_remove(zx_al_claim, zx_al_claim_token)
                            if zx_al_removed is no then
                                set zx_al_try to LOCK_ATTEMPTS
                            end
                        else
                            zx_lock_compare_remove(zx_al_claim, zx_al_claim_token)
                        end
                    end
                end
            end
            set zx_al_try to zx_al_try + 1
            if zx_al_try < LOCK_ATTEMPTS then
                time.sleep(LOCK_SLEEP_SECONDS)
            end
        end
        give back {ok: no, path: zx_al_path, token: zx_al_safe_token, message: "database is locked by another process"}
    end
    to zx_acquire_lock(zx_al_path, zx_al_token)
        give back zx_acquire_lock_hooked(zx_al_path, zx_al_token, {})
    end
    to zx_release_lock_hooked(zx_rl_lock, zx_rl_hooks)
        set zx_rl_hooks to zx_test_lock_hooks(zx_rl_hooks)
        if not is_record(zx_rl_lock) or zx_get(zx_rl_lock, "ok", no) is no then
            give back nothing
        end
        set zx_rl_path to zx_get(zx_rl_lock, "path", "")
        if not is_text(zx_rl_path) or zx_rl_path is "" then
            give back nothing
        end
        set zx_rl_token to zx_sanitize_token(zx_get(zx_rl_lock, "token", ""))
        if zx_rl_token is "" then
            give back nothing
        end
        // Coordinate release with acquisition through a separately owned
        // gate. Both gate release and lock release use pinned-inode
        // compare-and-remove, so a raced replacement is restored/preserved.
        set zx_rl_gate_token to zx_effective_token("gate-" + zx_rl_token)
        set zx_rl_gate to zx_lock_gate_acquire(zx_rl_path, zx_rl_gate_token)
        if zx_rl_gate.ok is no then
            give back nothing
        end
        // Test-only race injection occurs before ownership verification and
        // compare-remove, never between the ownership check and removal. A
        // simulated replacement therefore fails the token check and is
        // preserved exactly like any other raced replacement.
        set zx_rl_hook_replace to zx_get(zx_rl_hooks, "replace_before_release_rename", "")
        if is_text(zx_rl_hook_replace) and zx_rl_hook_replace is not "" then
            try
                files.write(zx_rl_path, zx_rl_hook_replace)
            catch zx_rl_hook_problem
            end
        end
        set zx_rl_anchor to zx_lock_anchor_open(zx_rl_path)
        if zx_rl_anchor.ok is no then
            zx_lock_gate_release(zx_rl_gate)
            give back nothing
        end
        set zx_rl_owned to no
        if zx_get(zx_rl_anchor.owner, "token", "") is zx_rl_token then
            set zx_rl_owned to yes
        end
        try
            files.close(zx_rl_anchor.handle)
        catch zx_rl_close_problem
        end
        if zx_rl_owned is no then
            zx_lock_gate_release(zx_rl_gate)
            give back nothing
        end
        zx_lock_compare_remove(zx_rl_path, zx_rl_token)
        zx_lock_gate_release(zx_rl_gate)
        give back nothing
    end
    to zx_release_lock(zx_rl_lock)
        give back zx_release_lock_hooked(zx_rl_lock, {})
    end
    to zx_default_db_path()
        give back zx_per_user_path(DEFAULT_DB)
    end
    to zx_integrity_key_path()
        give back zx_per_user_path(".zoxide.key")
    end
    to zx_integrity_key_file_text(zx_ikft_raw)
        if not is_text(zx_ikft_raw) then
            give back ""
        end
        if text.ends_with(zx_ikft_raw, "\r\n") then
            give back text.slice(zx_ikft_raw, 0, length(zx_ikft_raw) - 2)
        end
        if text.ends_with(zx_ikft_raw, "\n") then
            give back text.slice(zx_ikft_raw, 0, length(zx_ikft_raw) - 1)
        end
        give back zx_ikft_raw
    end
    to zx_integrity_key_valid(zx_ikv_value)
        if not is_text(zx_ikv_value) then
            give back no
        end
        set zx_ikv_bytes to []
        try
            set zx_ikv_bytes to bytes.from_text(zx_ikv_value)
            if length(zx_ikv_bytes) < 32 or length(zx_ikv_bytes) > 1024 then
                give back no
            end
            if regex.is_match(zx_ikv_value, "\\A[A-Za-z0-9._~+/=-]+\\z") is no then
                give back no
            end
            give back yes
        catch zx_ikv_problem
            give back no
        end
    end
    to zx_integrity_key_status_at(zx_iksa_path)
        if not is_text(zx_iksa_path) or zx_iksa_path is "" then
            give back {ok: no, key: "", state: "untrusted", message: "integrity key path is invalid"}
        end
        if zx_private_state_path_trusted(zx_iksa_path) is no then
            give back {ok: no, key: "", state: "untrusted", message: "integrity key path is not in a private state directory"}
        end
        set zx_iksa_meta to zx_lstat_basic(zx_iksa_path)
        if zx_iksa_meta is not nothing and zx_stat_private_for_path(zx_iksa_path, zx_iksa_meta) is no then
            give back {ok: no, key: "", state: "untrusted", message: "integrity key permissions are not private"}
        end
        set zx_iksa_read to zx_read_bounded_regular_file(zx_iksa_path, 2048)
        if zx_iksa_read.ok is yes then
            set zx_iksa_existing to zx_integrity_key_file_text(zx_iksa_read.text)
            if zx_integrity_key_valid(zx_iksa_existing) is yes then
                give back {ok: yes, key: zx_iksa_existing, state: "ok", message: ""}
            end
            if zx_byte_length(zx_iksa_read.text) is 0 or text.trim(zx_iksa_read.text) is "" then
                give back {ok: no, key: "", state: "incomplete", message: "integrity key file is incomplete"}
            end
            // An existing malformed key fails closed; never replace it silently.
            give back {ok: no, key: "", state: "malformed", message: "integrity key file is malformed"}
        end
        if zx_get(zx_iksa_read, "missing", no) is yes then
            give back {ok: no, key: "", state: "missing", message: "integrity key is missing"}
        end
        give back {ok: no, key: "", state: "error", message: "cannot read integrity key: " + zx_text_or(zx_get(zx_iksa_read, "message", ""), "unreadable")}
    end
    to zx_integrity_key_state_present(zx_iksp_key_path)
        // Key loss must never silently rotate a key that authenticates existing
        // database/backup state. Treat any database or backup file in the same
        // state directory as authenticated state and fail closed. Only a fresh
        // state directory with no database/backup may mint a new key.
        if not is_text(zx_iksp_key_path) or zx_iksp_key_path is "" then
            give back yes
        end
        set zx_iksp_parts to text.split(zx_iksp_key_path, "/")
        if not is_list(zx_iksp_parts) or length(zx_iksp_parts) < 2 then
            give back yes
        end
        set zx_iksp_leaf to zx_iksp_parts[length(zx_iksp_parts) - 1]
        if not is_text(zx_iksp_leaf) or zx_iksp_leaf is "" then
            give back yes
        end
        set zx_iksp_dir to text.slice(zx_iksp_key_path, 0, length(zx_iksp_key_path) - length(zx_iksp_leaf) - 1)
        if zx_iksp_dir is "" then
            set zx_iksp_dir to "/"
        end
        set zx_iksp_entries to nothing
        try
            set zx_iksp_entries to path.list(zx_iksp_dir)
        catch zx_iksp_list_problem
            set zx_iksp_entries to nothing
        end
        if not is_list(zx_iksp_entries) then
            give back yes
        end
        for each zx_iksp_entry in zx_iksp_entries
            set zx_iksp_name to to_text(zx_iksp_entry)
            if text.ends_with(zx_iksp_name, ".db") or text.ends_with(zx_iksp_name, ".db" + BACKUP_SUFFIX) then
                set zx_iksp_db_path to zx_iksp_dir + "/" + zx_iksp_name
                if zx_lstat_basic(zx_iksp_db_path) is not nothing then
                    // A freshly migrating legacy (unkeyed) database is not
                    // authenticated state; allow a fresh key to be minted for
                    // it. Native signed databases, and anything empty or
                    // malformed, still block key regeneration fail-closed.
                    set zx_iksp_read to zx_read_bounded_regular_file(zx_iksp_db_path, MAX_DB_BYTES)
                    if zx_get(zx_iksp_read, "ok", no) is no then
                        give back yes
                    end
                    set zx_iksp_text to zx_text_or(zx_get(zx_iksp_read, "text", ""), "")
                    if zx_iksp_text is "" then
                        give back yes
                    end
                    if text.starts_with(zx_iksp_text, DB_FORMAT) then
                        give back yes
                    end
                    set zx_iksp_legacy to zx_parse_legacy_db(zx_iksp_text, 0)
                    if zx_get(zx_iksp_legacy, "ok", no) is no or zx_get(zx_iksp_legacy, "legacy", no) is no then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to zx_integrity_key_at(zx_ika_path)
        if not is_text(zx_ika_path) or zx_ika_path is "" then
            give back ""
        end
        set zx_ika_status to zx_integrity_key_status_at(zx_ika_path)
        if zx_ika_status.ok is yes then
            give back zx_ika_status.key
        end
        if zx_ika_status.state is not "missing" and zx_ika_status.state is not "incomplete" then
            give back ""
        end
        if zx_integrity_key_state_present(zx_ika_path) is yes then
            // Missing, zero-byte, or truncated key with existing database or
            // backup state fails closed. It is never silently replaced.
            give back ""
        end
        // Serialize creation and incomplete-key recovery so two processes can
        // never delete each other's freshly created valid key.
        set zx_ika_lock_token to zx_effective_token("key-" + hash.sha256(zx_ika_path) + "-" + uuid.generate())
        set zx_ika_lock to zx_acquire_lock(zx_ika_path + LOCK_SUFFIX, zx_ika_lock_token)
        if zx_ika_lock.ok is no then
            give back ""
        end
        set zx_ika_recheck to zx_integrity_key_status_at(zx_ika_path)
        if zx_ika_recheck.ok is yes then
            zx_release_lock(zx_ika_lock)
            give back zx_ika_recheck.key
        end
        if zx_ika_recheck.state is not "missing" and zx_ika_recheck.state is not "incomplete" then
            zx_release_lock(zx_ika_lock)
            give back ""
        end
        // Recheck state under the key lock so a concurrent database save
        // cannot race with key creation.
        if zx_integrity_key_state_present(zx_ika_path) is yes then
            zx_release_lock(zx_ika_lock)
            give back ""
        end
        if zx_ika_recheck.state is "incomplete" then
            // Detach the incomplete path to a unique tombstone and inspect the
            // detached bytes before deleting anything. If a concurrent writer
            // completed a valid key, restore or adopt it instead of dropping it.
            set zx_ika_tomb to zx_ika_path + ".incomplete." + hash.sha256(zx_ika_lock.token + ":" + zx_unique_token())
            if zx_ika_tomb is zx_ika_path or zx_lstat_basic(zx_ika_tomb) is not nothing then
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            set zx_ika_renamed to no
            try
                files.rename(zx_ika_path, zx_ika_tomb)
                set zx_ika_renamed to yes
            catch zx_ika_rename_problem
                set zx_ika_renamed to no
            end
            if zx_ika_renamed is no then
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            set zx_ika_tomb_read to zx_read_bounded_regular_file(zx_ika_tomb, 2048)
            set zx_ika_tomb_value to ""
            if zx_ika_tomb_read.ok is yes then
                set zx_ika_tomb_value to zx_integrity_key_file_text(zx_ika_tomb_read.text)
            end
            if zx_integrity_key_valid(zx_ika_tomb_value) is yes then
                if zx_lstat_basic(zx_ika_path) is nothing then
                    if zx_create_private_file(zx_ika_path, zx_ika_tomb_value + "\n") is yes then
                        zx_remove_quiet(zx_ika_tomb)
                        zx_release_lock(zx_ika_lock)
                        give back zx_ika_tomb_value
                    end
                end
                set zx_ika_after_tomb to zx_integrity_key_status_at(zx_ika_path)
                if zx_ika_after_tomb.ok is yes then
                    zx_remove_quiet(zx_ika_tomb)
                    zx_release_lock(zx_ika_lock)
                    give back zx_ika_after_tomb.key
                end
                // Preserve an unrecovered valid key rather than deleting it.
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            // Detached bytes are still empty/incomplete: safe to discard.
            zx_remove_quiet(zx_ika_tomb)
            set zx_ika_after_detach to zx_integrity_key_status_at(zx_ika_path)
            if zx_ika_after_detach.ok is yes then
                zx_release_lock(zx_ika_lock)
                give back zx_ika_after_detach.key
            end
            if zx_ika_after_detach.state is not "missing" then
                zx_release_lock(zx_ika_lock)
                give back ""
            end
        end
        set zx_ika_generated to hash.sha256(uuid.generate() + ":" + to_text(time.now().seconds) + ":" + to_text(zx_current_pid()) + ":" + zx_unique_token())
        if zx_create_private_file(zx_ika_path, zx_ika_generated + "\n") is yes then
            set zx_ika_created_meta to zx_lstat_basic(zx_ika_path)
            if zx_ika_created_meta is nothing or zx_stat_private_for_path(zx_ika_path, zx_ika_created_meta) is no then
                // Only remove the file when it still contains our generated key.
                set zx_ika_own_read to zx_read_bounded_regular_file(zx_ika_path, 2048)
                if zx_ika_own_read.ok is yes and zx_integrity_key_file_text(zx_ika_own_read.text) is zx_ika_generated then
                    zx_remove_quiet(zx_ika_path)
                end
                zx_release_lock(zx_ika_lock)
                give back ""
            end
            set zx_ika_verify to zx_read_bounded_regular_file(zx_ika_path, 2048)
            if zx_ika_verify.ok is yes and zx_integrity_key_file_text(zx_ika_verify.text) is zx_ika_generated then
                zx_release_lock(zx_ika_lock)
                give back zx_ika_generated
            end
            // Never delete an unknown replacement; adopt a valid key if one appeared.
            set zx_ika_after_verify to zx_integrity_key_status_at(zx_ika_path)
            zx_release_lock(zx_ika_lock)
            if zx_ika_after_verify.ok is yes then
                give back zx_ika_after_verify.key
            end
            give back ""
        end
        set zx_ika_after_create to zx_integrity_key_status_at(zx_ika_path)
        zx_release_lock(zx_ika_lock)
        if zx_ika_after_create.ok is yes then
            give back zx_ika_after_create.key
        end
        give back ""
    end
    to zx_integrity_key()
        give back zx_integrity_key_at(zx_integrity_key_path())
    end
    to zx_hmac_tables_ensure()
        try
            set zx_hmac_tables_probe to zx_hmac_ipad_table
        catch zx_hmac_tables_problem
            set zx_hmac_ipad_table to [54, 55, 52, 53, 50, 51, 48, 49, 62, 63, 60, 61, 58, 59, 56, 57, 38, 39, 36, 37, 34, 35, 32, 33, 46, 47, 44, 45, 42, 43, 40, 41, 22, 23, 20, 21, 18, 19, 16, 17, 30, 31, 28, 29, 26, 27, 24, 25, 6, 7, 4, 5, 2, 3, 0, 1, 14, 15, 12, 13, 10, 11, 8, 9, 118, 119, 116, 117, 114, 115, 112, 113, 126, 127, 124, 125, 122, 123, 120, 121, 102, 103, 100, 101, 98, 99, 96, 97, 110, 111, 108, 109, 106, 107, 104, 105, 86, 87, 84, 85, 82, 83, 80, 81, 94, 95, 92, 93, 90, 91, 88, 89, 70, 71, 68, 69, 66, 67, 64, 65, 78, 79, 76, 77, 74, 75, 72, 73, 182, 183, 180, 181, 178, 179, 176, 177, 190, 191, 188, 189, 186, 187, 184, 185, 166, 167, 164, 165, 162, 163, 160, 161, 174, 175, 172, 173, 170, 171, 168, 169, 150, 151, 148, 149, 146, 147, 144, 145, 158, 159, 156, 157, 154, 155, 152, 153, 134, 135, 132, 133, 130, 131, 128, 129, 142, 143, 140, 141, 138, 139, 136, 137, 246, 247, 244, 245, 242, 243, 240, 241, 254, 255, 252, 253, 250, 251, 248, 249, 230, 231, 228, 229, 226, 227, 224, 225, 238, 239, 236, 237, 234, 235, 232, 233, 214, 215, 212, 213, 210, 211, 208, 209, 222, 223, 220, 221, 218, 219, 216, 217, 198, 199, 196, 197, 194, 195, 192, 193, 206, 207, 204, 205, 202, 203, 200, 201]
            set zx_hmac_opad_table to [92, 93, 94, 95, 88, 89, 90, 91, 84, 85, 86, 87, 80, 81, 82, 83, 76, 77, 78, 79, 72, 73, 74, 75, 68, 69, 70, 71, 64, 65, 66, 67, 124, 125, 126, 127, 120, 121, 122, 123, 116, 117, 118, 119, 112, 113, 114, 115, 108, 109, 110, 111, 104, 105, 106, 107, 100, 101, 102, 103, 96, 97, 98, 99, 28, 29, 30, 31, 24, 25, 26, 27, 20, 21, 22, 23, 16, 17, 18, 19, 12, 13, 14, 15, 8, 9, 10, 11, 4, 5, 6, 7, 0, 1, 2, 3, 60, 61, 62, 63, 56, 57, 58, 59, 52, 53, 54, 55, 48, 49, 50, 51, 44, 45, 46, 47, 40, 41, 42, 43, 36, 37, 38, 39, 32, 33, 34, 35, 220, 221, 222, 223, 216, 217, 218, 219, 212, 213, 214, 215, 208, 209, 210, 211, 204, 205, 206, 207, 200, 201, 202, 203, 196, 197, 198, 199, 192, 193, 194, 195, 252, 253, 254, 255, 248, 249, 250, 251, 244, 245, 246, 247, 240, 241, 242, 243, 236, 237, 238, 239, 232, 233, 234, 235, 228, 229, 230, 231, 224, 225, 226, 227, 156, 157, 158, 159, 152, 153, 154, 155, 148, 149, 150, 151, 144, 145, 146, 147, 140, 141, 142, 143, 136, 137, 138, 139, 132, 133, 134, 135, 128, 129, 130, 131, 188, 189, 190, 191, 184, 185, 186, 187, 180, 181, 182, 183, 176, 177, 178, 179, 172, 173, 174, 175, 168, 169, 170, 171, 164, 165, 166, 167, 160, 161, 162, 163]
        end
        give back nothing
    end
    to zx_xor_byte(zx_xb_left, zx_xb_right)
        // Kept for API compatibility and general use; fixed HMAC constants use
        // precomputed lookup tables below.
        set zx_xb_a to floor(zx_xb_left) % 256
        set zx_xb_b to floor(zx_xb_right) % 256
        set zx_xb_result to 0
        set zx_xb_place to 1
        while zx_xb_a > 0 or zx_xb_b > 0
            set zx_xb_a_bit to zx_xb_a % 2
            set zx_xb_b_bit to zx_xb_b % 2
            if zx_xb_a_bit is not zx_xb_b_bit then
                set zx_xb_result to zx_xb_result + zx_xb_place
            end
            set zx_xb_a to floor(zx_xb_a / 2)
            set zx_xb_b to floor(zx_xb_b / 2)
            set zx_xb_place to zx_xb_place * 2
        end
        give back zx_xb_result
    end
    to zx_strict_byte(zx_sb_value)
        if is_number(zx_sb_value) is no then
            give back nothing
        end
        if zx_finite_number(zx_sb_value) is no then
            give back nothing
        end
        set zx_sb_int to zx_int_in_range(zx_sb_value, 0, 255)
        if zx_sb_int is nothing then
            give back nothing
        end
        give back zx_sb_int
    end
    to zx_hmac_sha256_bytes(zx_hb_key, zx_hb_message)
        if not is_list(zx_hb_key) or not is_list(zx_hb_message) then
            give back ""
        end
        if length(zx_hb_key) > MAX_HMAC_KEY_BYTES or length(zx_hb_message) > MAX_HMAC_BYTES then
            give back ""
        end
        // Validate and copy byte lists inline. This loop runs for every byte
        // of every digest, so nested helper calls here dominate HMAC cost.
        set zx_hb_k to []
        for each zx_hb_kb in zx_hb_key
            if is_number(zx_hb_kb) is no then
                give back ""
            end
            if zx_hb_kb is not zx_hb_kb then
                give back ""
            end
            if zx_hb_kb < 0 or zx_hb_kb > 255 then
                give back ""
            end
            set zx_hb_kbv to floor(zx_hb_kb)
            if is_number(zx_hb_kbv) is no or zx_hb_kbv is not zx_hb_kb then
                give back ""
            end
            set zx_hb_k to push(zx_hb_k, zx_hb_kbv)
        end
        set zx_hb_m to []
        for each zx_hb_mb in zx_hb_message
            if is_number(zx_hb_mb) is no then
                give back ""
            end
            if zx_hb_mb is not zx_hb_mb then
                give back ""
            end
            if zx_hb_mb < 0 or zx_hb_mb > 255 then
                give back ""
            end
            set zx_hb_mbv to floor(zx_hb_mb)
            if is_number(zx_hb_mbv) is no or zx_hb_mbv is not zx_hb_mb then
                give back ""
            end
            set zx_hb_m to push(zx_hb_m, zx_hb_mbv)
        end
        if length(zx_hb_k) > 64 then
            try
                set zx_hb_k to hex.decode(hash.sha256(zx_hb_k))
            catch zx_hb_key_problem
                give back ""
            end
            if not is_list(zx_hb_k) or length(zx_hb_k) is not 32 then
                give back ""
            end
        end
        while length(zx_hb_k) < 64
            set zx_hb_k to push(zx_hb_k, 0)
        end
        zx_hmac_tables_ensure()
        set zx_hb_inner to []
        set zx_hb_outer to []
        set zx_hb_i to 0
        while zx_hb_i < 64
            set zx_hb_byte to zx_hb_k[zx_hb_i]
            set zx_hb_inner to push(zx_hb_inner, zx_hmac_ipad_table[zx_hb_byte])
            set zx_hb_outer to push(zx_hb_outer, zx_hmac_opad_table[zx_hb_byte])
            set zx_hb_i to zx_hb_i + 1
        end
        for each zx_hb_mb in zx_hb_m
            set zx_hb_inner to push(zx_hb_inner, zx_hb_mb)
        end
        set zx_hb_inner_hash to []
        try
            set zx_hb_inner_hash to hex.decode(hash.sha256(zx_hb_inner))
        catch zx_hb_inner_problem
            give back ""
        end
        if not is_list(zx_hb_inner_hash) or length(zx_hb_inner_hash) is not 32 then
            give back ""
        end
        set zx_hb_k2 to 0
        while zx_hb_k2 < 32
            set zx_hb_outer to push(zx_hb_outer, zx_hb_inner_hash[zx_hb_k2])
            set zx_hb_k2 to zx_hb_k2 + 1
        end
        set zx_hb_digest to ""
        try
            set zx_hb_digest to hash.sha256(zx_hb_outer)
        catch zx_hb_outer_problem
            give back ""
        end
        if not is_text(zx_hb_digest) or length(zx_hb_digest) is not 64 then
            give back ""
        end
        give back zx_hb_digest
    end
    to zx_hmac_sha256(zx_hm_key_text, zx_hm_message_text)
        if not is_text(zx_hm_key_text) or not is_text(zx_hm_message_text) then
            give back ""
        end
        if zx_byte_length(zx_hm_key_text) > MAX_HMAC_KEY_BYTES or zx_byte_length(zx_hm_message_text) > MAX_HMAC_BYTES then
            give back ""
        end
        set zx_hm_key to []
        set zx_hm_msg to []
        try
            set zx_hm_key to bytes.from_text(zx_hm_key_text)
            set zx_hm_msg to bytes.from_text(zx_hm_message_text)
        catch zx_hm_problem
            give back ""
        end
        if not is_list(zx_hm_key) or not is_list(zx_hm_msg) then
            give back ""
        end
        give back zx_hmac_sha256_bytes(zx_hm_key, zx_hm_msg)
    end
    to zx_db_checksum_with_key(zx_dck_body, zx_dck_key)
        if not is_text(zx_dck_key) or zx_dck_key is "" then
            give back ""
        end
        give back zx_hmac_sha256(zx_dck_key, INTEGRITY_DOMAIN + zx_dck_body)
    end
    to zx_db_checksum(zx_dc_body)
        set zx_dc_key to zx_integrity_key()
        if zx_dc_key is "" then
            give back ""
        end
        give back zx_db_checksum_with_key(zx_dc_body, zx_dc_key)
    end
    to zx_constant_time_equal(zx_cte_left, zx_cte_right)
        // Fixed 64-iteration comparison with no early return and no input
        // scanning: bytes are translated through a fixed 256-entry lowercase
        // hex map so case folding, validation, and mismatch accumulation all
        // happen in one constant-length pass.
        if not is_text(zx_cte_left) or not is_text(zx_cte_right) then
            give back no
        end
        if zx_byte_length(zx_cte_left) is not 64 or zx_byte_length(zx_cte_right) is not 64 then
            give back no
        end
        if length(zx_cte_left) is not 64 or length(zx_cte_right) is not 64 then
            give back no
        end
        set zx_cte_lbytes to []
        set zx_cte_rbytes to []
        try
            set zx_cte_lbytes to bytes.from_text(zx_cte_left)
            set zx_cte_rbytes to bytes.from_text(zx_cte_right)
        catch zx_cte_bytes_problem
            give back no
        end
        if not is_list(zx_cte_lbytes) or not is_list(zx_cte_rbytes) then
            give back no
        end
        if length(zx_cte_lbytes) is not 64 or length(zx_cte_rbytes) is not 64 then
            give back no
        end
        set zx_cte_map to [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, -1, -1, -1, -1, -1, -1, -1, 97, 98, 99, 100, 101, 102, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 97, 98, 99, 100, 101, 102, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
        set zx_cte_invalid_sum to 0
        set zx_cte_diff_sum to 0
        set zx_cte_i to 0
        while zx_cte_i < 64
            set zx_cte_lv to zx_cte_map[zx_cte_lbytes[zx_cte_i]]
            set zx_cte_rv to zx_cte_map[zx_cte_rbytes[zx_cte_i]]
            if zx_cte_lv < 0 then
                set zx_cte_invalid_sum to zx_cte_invalid_sum + 1
            end
            if zx_cte_rv < 0 then
                set zx_cte_invalid_sum to zx_cte_invalid_sum + 1
            end
            if zx_cte_lv is not zx_cte_rv then
                set zx_cte_diff_sum to zx_cte_diff_sum + 1
            end
            set zx_cte_i to zx_cte_i + 1
        end
        if zx_cte_invalid_sum > 0 or zx_cte_diff_sum > 0 then
            give back no
        end
        give back yes
    end
    to zx_normalize_path(zx_np_value, zx_np_options)
        set zx_np_opts to zx_record_or(zx_np_options)
        if not is_text(zx_np_value) then
            give back ""
        end
        if zx_np_value is "" or text.contains(zx_np_value, NUL_BYTE) or zx_byte_length(zx_np_value) > MAX_PATH_LENGTH or zx_text_has_path_control(zx_np_value) is yes then
            give back ""
        end
        set zx_np_clean to zx_np_value
        set zx_np_clean to to_text(path.normalize(zx_np_clean))
        if zx_np_clean is "" then
            give back ""
        end
        if zx_get(zx_np_opts, "resolve", no) is yes then
            try
                set zx_np_clean to to_text(path.resolve(zx_np_clean))
            catch zx_np_problem
                give back ""
            end
        end
        if text.starts_with(zx_np_clean, "/") is no then
            give back ""
        end
        give back zx_np_clean
    end
    to zx_option_db_path(zx_od_options)
        set zx_od_opts to zx_record_or(zx_od_options)
        for each zx_od_name in ["db_path", "database", "db", "path"]
            set zx_od_value to zx_get(zx_od_opts, zx_od_name, nothing)
            if zx_od_value is not nothing and is_text(zx_od_value) then
                if zx_od_value is not "" then
                    give back zx_od_value
                end
            end
        end
        give back zx_default_db_path()
    end
    to zx_work_budget_new(zx_wbn_steps, zx_wbn_bytes)
        give back {steps: 0, bytes: 0, max_steps: zx_wbn_steps, max_bytes: zx_wbn_bytes, exhausted: no}
    end
    to zx_budget_clone(zx_bc_budget)
        if not is_record(zx_bc_budget) then
            give back zx_work_budget_new(0, 0)
        end
        give back {
            steps: zx_get(zx_bc_budget, "steps", 0),
            bytes: zx_get(zx_bc_budget, "bytes", 0),
            max_steps: zx_get(zx_bc_budget, "max_steps", MAX_EXCLUSION_BUDGET_STEPS),
            max_bytes: zx_get(zx_bc_budget, "max_bytes", MAX_EXCLUSION_BUDGET_BYTES),
            exhausted: zx_get(zx_bc_budget, "exhausted", no)
        }
    end
    to zx_budget_step_copy(zx_bsc_budget)
        if not is_record(zx_bsc_budget) then
            give back {ok: no, budget: zx_work_budget_new(0, 0)}
        end
        set zx_bsc_b to zx_bsc_budget
        if zx_bsc_b.exhausted is yes then
            give back {ok: no, budget: zx_bsc_b}
        end
        set zx_bsc_next to zx_bsc_b.steps + 1
        set zx_bsc_b.steps to zx_bsc_next
        if zx_bsc_next > zx_bsc_b.max_steps then
            set zx_bsc_b.exhausted to yes
            give back {ok: no, budget: zx_bsc_b}
        end
        give back {ok: yes, budget: zx_bsc_b}
    end
    to zx_budget_bytes_copy(zx_bbc_budget, zx_bbc_amount)
        if not is_record(zx_bbc_budget) then
            give back {ok: no, budget: zx_work_budget_new(0, 0)}
        end
        set zx_bbc_b to zx_bbc_budget
        if zx_bbc_b.exhausted is yes then
            give back {ok: no, budget: zx_bbc_b}
        end
        set zx_bbc_next to zx_bbc_b.bytes + zx_bbc_amount
        set zx_bbc_b.bytes to zx_bbc_next
        if zx_bbc_next > zx_bbc_b.max_bytes then
            set zx_bbc_b.exhausted to yes
            give back {ok: no, budget: zx_bbc_b}
        end
        give back {ok: yes, budget: zx_bbc_b}
    end
    to zx_budget_steps_copy(zx_bsc_budget, zx_bsc_amount)
        if not is_record(zx_bsc_budget) then
            give back {ok: no, budget: zx_work_budget_new(0, 0)}
        end
        set zx_bsc_b to zx_bsc_budget
        if zx_bsc_b.exhausted is yes then
            give back {ok: no, budget: zx_bsc_b}
        end
        set zx_bsc_next to zx_bsc_b.steps + zx_bsc_amount
        set zx_bsc_b.steps to zx_bsc_next
        if zx_bsc_next > zx_bsc_b.max_steps then
            set zx_bsc_b.exhausted to yes
            give back {ok: no, budget: zx_bsc_b}
        end
        give back {ok: yes, budget: zx_bsc_b}
    end
    to zx_glob_match_budget(zx_gmb_value, zx_gmb_pattern, zx_gmb_budget)
        set zx_gmb_b to zx_gmb_budget
        set zx_gmb_v to to_text(zx_gmb_value)
        set zx_gmb_p to to_text(zx_gmb_pattern)
        if zx_byte_length(zx_gmb_p) > MAX_EXCLUDE_PATTERN or zx_byte_length(zx_gmb_v) > MAX_PATH_LENGTH then
            give back {match: no, budget: zx_gmb_b}
        end
        set zx_gmb_byte_res to zx_budget_bytes_copy(zx_gmb_b, zx_byte_length(zx_gmb_v) + zx_byte_length(zx_gmb_p) + 32)
        set zx_gmb_b to zx_gmb_byte_res.budget
        if zx_gmb_byte_res.ok is no then
            give back {match: no, budget: zx_gmb_b}
        end
        // Charge for the initial pattern scan as well as every inspected
        // value/pattern character below.
        set zx_gmb_pre to zx_budget_steps_copy(zx_gmb_b, length(zx_gmb_p) + 1)
        set zx_gmb_b to zx_gmb_pre.budget
        if zx_gmb_pre.ok is no then
            give back {match: no, budget: zx_gmb_b}
        end
        set zx_gmb_vi to 0
        set zx_gmb_pi to 0
        set zx_gmb_star to -1
        set zx_gmb_match to 0
        set zx_gmb_steps to 0
        while zx_gmb_vi < length(zx_gmb_v)
            set zx_gmb_steps to zx_gmb_steps + 1
            set zx_gmb_take to zx_budget_steps_copy(zx_gmb_b, 4)
            set zx_gmb_b to zx_gmb_take.budget
            if zx_gmb_steps > MAX_GLOB_STEPS or zx_gmb_take.ok is no then
                give back {match: no, budget: zx_gmb_b}
            end
            set zx_gmb_hit to no
            if zx_gmb_pi < length(zx_gmb_p) then
                set zx_gmb_pc to zx_char_at(zx_gmb_p, zx_gmb_pi)
                if zx_gmb_pc is "*" then
                    set zx_gmb_star to zx_gmb_pi
                    set zx_gmb_match to zx_gmb_vi
                    set zx_gmb_pi to zx_gmb_pi + 1
                    set zx_gmb_hit to yes
                else if zx_gmb_pc is "?" or zx_gmb_pc is zx_char_at(zx_gmb_v, zx_gmb_vi) then
                    set zx_gmb_vi to zx_gmb_vi + 1
                    set zx_gmb_pi to zx_gmb_pi + 1
                    set zx_gmb_hit to yes
                end
            end
            if zx_gmb_hit is no then
                if zx_gmb_star >= 0 then
                    set zx_gmb_steps to zx_gmb_steps + 1
                    set zx_gmb_take2 to zx_budget_steps_copy(zx_gmb_b, 4)
                    set zx_gmb_b to zx_gmb_take2.budget
                    if zx_gmb_steps > MAX_GLOB_STEPS or zx_gmb_take2.ok is no then
                        give back {match: no, budget: zx_gmb_b}
                    end
                    set zx_gmb_match to zx_gmb_match + 1
                    if zx_gmb_match > length(zx_gmb_v) then
                        give back {match: no, budget: zx_gmb_b}
                    end
                    set zx_gmb_vi to zx_gmb_match
                    set zx_gmb_pi to zx_gmb_star + 1
                else
                    give back {match: no, budget: zx_gmb_b}
                end
            end
        end
        while zx_gmb_pi < length(zx_gmb_p) and zx_char_at(zx_gmb_p, zx_gmb_pi) is "*"
            set zx_gmb_tail to zx_budget_step_copy(zx_gmb_b)
            set zx_gmb_b to zx_gmb_tail.budget
            if zx_gmb_tail.ok is no then
                give back {match: no, budget: zx_gmb_b}
            end
            set zx_gmb_pi to zx_gmb_pi + 1
        end
        give back {match: zx_gmb_pi is length(zx_gmb_p), budget: zx_gmb_b}
    end
    to zx_glob_match(zx_gm_value, zx_gm_pattern)
        set zx_gm_budget to zx_work_budget_new(MAX_GLOB_STEPS, MAX_SAFE_INTEGER)
        set zx_gm_result to zx_glob_match_budget(zx_gm_value, zx_gm_pattern, zx_gm_budget)
        give back zx_gm_result.match
    end
    to zx_rx_char_at_state(zx_rxcs_state)
        if zx_rxcs_state.pos < 0 or zx_rxcs_state.pos >= zx_rxcs_state.length then
            give back ""
        end
        give back zx_char_at(zx_rxcs_state.pattern, zx_rxcs_state.pos)
    end
    to zx_rx_parse_bound(zx_rxpb_text)
        if not is_text(zx_rxpb_text) or zx_rxpb_text is "" or length(zx_rxpb_text) > 2 then
            give back nothing
        end
        set zx_rxpb_i to 0
        while zx_rxpb_i < length(zx_rxpb_text)
            if text.index_of("0123456789", zx_char_at(zx_rxpb_text, zx_rxpb_i)) is nothing then
                give back nothing
            end
            set zx_rxpb_i to zx_rxpb_i + 1
        end
        give back zx_int_in_range(zx_rxpb_text, 0, MAX_REGEX_QUANTIFIER)
    end
    to zx_rx_parse_quant(zx_rxpq_state)
        set zx_rxpq_st to zx_rxpq_state
        set zx_rxpq_ch to zx_rx_char_at_state(zx_rxpq_st)
        if zx_rxpq_ch is "*" then
            set zx_rxpq_st.pos to zx_rxpq_st.pos + 1
            give back {ok: yes, state: zx_rxpq_st, min: 0, max: -1, message: ""}
        end
        if zx_rxpq_ch is "+" then
            set zx_rxpq_st.pos to zx_rxpq_st.pos + 1
            give back {ok: yes, state: zx_rxpq_st, min: 1, max: -1, message: ""}
        end
        if zx_rxpq_ch is "?" then
            set zx_rxpq_st.pos to zx_rxpq_st.pos + 1
            give back {ok: yes, state: zx_rxpq_st, min: 0, max: 1, message: ""}
        end
        if zx_rxpq_ch is "{" then
            set zx_rxpq_j to zx_rxpq_st.pos + 1
            set zx_rxpq_body to ""
            set zx_rxpq_closed to no
            while zx_rxpq_j < zx_rxpq_st.length and zx_rxpq_j - zx_rxpq_st.pos <= 8
                set zx_rxpq_c to zx_char_at(zx_rxpq_st.pattern, zx_rxpq_j)
                if zx_rxpq_c is "}" then
                    set zx_rxpq_closed to yes
                    break
                end
                if text.index_of("0123456789,", zx_rxpq_c) is nothing then
                    give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
                end
                set zx_rxpq_body to zx_rxpq_body + zx_rxpq_c
                set zx_rxpq_j to zx_rxpq_j + 1
            end
            if zx_rxpq_closed is no or zx_rxpq_body is "" then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            set zx_rxpq_parts to text.split(zx_rxpq_body, ",")
            if length(zx_rxpq_parts) > 2 or length(zx_rxpq_parts[0]) is 0 then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            set zx_rxpq_min to zx_rx_parse_bound(zx_rxpq_parts[0])
            if zx_rxpq_min is nothing then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            set zx_rxpq_max to zx_rxpq_min
            if length(zx_rxpq_parts) is 2 then
                if zx_rxpq_parts[1] is "" then
                    // Unbounded upper limit: compilation emits a bounded star
                    // loop around the minimum number of required copies.
                    set zx_rxpq_max to -1
                else
                    set zx_rxpq_max to zx_rx_parse_bound(zx_rxpq_parts[1])
                end
            end
            if zx_rxpq_max is nothing then
                give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
            end
            if zx_rxpq_max is not -1 then
                if zx_rxpq_max < zx_rxpq_min or zx_rxpq_max > MAX_REGEX_QUANTIFIER then
                    give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "invalid quantifier"}
                end
            end
            set zx_rxpq_st.pos to zx_rxpq_j + 1
            give back {ok: yes, state: zx_rxpq_st, min: zx_rxpq_min, max: zx_rxpq_max, message: ""}
        end
        give back {ok: no, state: zx_rxpq_st, min: 0, max: 0, message: "missing quantifier"}
    end
    to zx_rx_parse_escape_node(zx_rxpe_pattern, zx_rxpe_pos)
        if zx_rxpe_pos + 1 >= length(zx_rxpe_pattern) then
            give back {ok: no, pos: zx_rxpe_pos, node: nothing, message: "trailing escape"}
        end
        set zx_rxpe_code to zx_char_at(zx_rxpe_pattern, zx_rxpe_pos + 1)
        if text.index_of("0123456789", zx_rxpe_code) is not nothing then
            give back {ok: no, pos: zx_rxpe_pos, node: nothing, message: "backreferences are not supported"}
        end
        if zx_rxpe_code is "A" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_start"}, message: ""}
        end
        if zx_rxpe_code is "Z" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_end"}, message: ""}
        end
        if zx_rxpe_code is "b" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_boundary"}, message: ""}
        end
        if zx_rxpe_code is "B" then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "anchor_nonboundary"}, message: ""}
        end
        if text.index_of("dDwWsS", zx_rxpe_code) is not nothing then
            give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "escape", code: zx_rxpe_code}, message: ""}
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", zx_rxpe_code) is not nothing then
            give back {ok: no, pos: zx_rxpe_pos, node: nothing, message: "unsupported escape"}
        end
        give back {ok: yes, pos: zx_rxpe_pos + 2, node: {kind: "literal", ch: zx_rxpe_code}, message: ""}
    end
    to zx_rx_parse_class_node(zx_rxpc_pattern, zx_rxpc_pos)
        set zx_rxpc_j to zx_rxpc_pos + 1
        set zx_rxpc_closed to no
        while zx_rxpc_j < length(zx_rxpc_pattern)
            set zx_rxpc_cc to zx_char_at(zx_rxpc_pattern, zx_rxpc_j)
            if zx_rxpc_cc is BACKSLASH_TEXT then
                if zx_rxpc_j + 1 >= length(zx_rxpc_pattern) then
                    break
                end
                set zx_rxpc_j to zx_rxpc_j + 2
            else if zx_rxpc_cc is "]" then
                set zx_rxpc_closed to yes
                break
            else
                set zx_rxpc_j to zx_rxpc_j + 1
            end
        end
        if zx_rxpc_closed is no or zx_rxpc_j <= zx_rxpc_pos + 1 then
            give back {ok: no, pos: zx_rxpc_pos, node: nothing, message: "unterminated character class"}
        end
        set zx_rxpc_raw to text.slice(zx_rxpc_pattern, zx_rxpc_pos, zx_rxpc_j - zx_rxpc_pos + 1)
        set zx_rxpc_inner to text.slice(zx_rxpc_raw, 1, length(zx_rxpc_raw) - 2)
        if zx_rxpc_inner is "" or zx_rxpc_inner is "^" then
            give back {ok: no, pos: zx_rxpc_pos, node: nothing, message: "empty character class"}
        end
        give back {ok: yes, pos: zx_rxpc_j + 1, node: {kind: "class", raw: zx_rxpc_raw}, message: ""}
    end
    to zx_rx_parse_pattern(zx_rxpp_pattern)
        if not is_text(zx_rxpp_pattern) or zx_rxpp_pattern is "" then
            give back {ok: no, branches: []}
        end
        if zx_byte_length(zx_rxpp_pattern) > MAX_REGEX_PATTERN then
            give back {ok: no, branches: []}
        end
        if zx_text_has_path_control(zx_rxpp_pattern) is yes then
            give back {ok: no, branches: []}
        end
        set zx_rxpp_len to length(zx_rxpp_pattern)
        set zx_rxpp_pos to 0
        set zx_rxpp_depth to 0
        set zx_rxpp_quants to 0
        set zx_rxpp_frames to collections.defaultdict(nothing)
        set zx_rxpp_frames to collections.put(zx_rxpp_frames, 0, {branches: [], current: [], complex: no, open_pos: -1})
        while zx_rxpp_pos < zx_rxpp_len
            set zx_rxpp_ctx to collections.get(zx_rxpp_frames, zx_rxpp_depth).value
            set zx_rxpp_ch to zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)
            if zx_rxpp_ch is "|" then
                if length(zx_rxpp_ctx.current) is 0 then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_ctx.branches to push(zx_rxpp_ctx.branches, zx_rxpp_ctx.current)
                set zx_rxpp_ctx.current to []
                set zx_rxpp_ctx.complex to yes
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, zx_rxpp_ctx)
                set zx_rxpp_pos to zx_rxpp_pos + 1
            else if zx_rxpp_ch is "(" then
                if zx_rxpp_pos + 1 < zx_rxpp_len and zx_char_at(zx_rxpp_pattern, zx_rxpp_pos + 1) is "?" then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_depth to zx_rxpp_depth + 1
                if zx_rxpp_depth > 32 then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, {branches: [], current: [], complex: no, open_pos: zx_rxpp_pos})
                set zx_rxpp_pos to zx_rxpp_pos + 1
            else if zx_rxpp_ch is ")" then
                if zx_rxpp_depth <= 0 or length(zx_rxpp_ctx.current) is 0 then
                    give back {ok: no, branches: []}
                end
                set zx_rxpp_child_branches to push(zx_rxpp_ctx.branches, zx_rxpp_ctx.current)
                set zx_rxpp_node to {kind: "group", branches: zx_rxpp_child_branches, complex: zx_rxpp_ctx.complex}
                set zx_rxpp_depth to zx_rxpp_depth - 1
                set zx_rxpp_pos to zx_rxpp_pos + 1
                set zx_rxpp_parent to collections.get(zx_rxpp_frames, zx_rxpp_depth).value
                if zx_rxpp_pos < zx_rxpp_len then
                    set zx_rxpp_nextc to zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)
                    if text.index_of("*+?{", zx_rxpp_nextc) is not nothing then
                        if zx_rxpp_node.complex is yes then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_qres to zx_rx_parse_quant({pattern: zx_rxpp_pattern, length: zx_rxpp_len, pos: zx_rxpp_pos})
                        if zx_rxpp_qres.ok is no then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_pos to zx_rxpp_qres.state.pos
                        set zx_rxpp_quants to zx_rxpp_quants + 1
                        if zx_rxpp_quants > MAX_REGEX_QUANTIFIERS then
                            give back {ok: no, branches: []}
                        end
                        if zx_rxpp_pos < zx_rxpp_len then
                            if text.index_of("*+?{", zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)) is not nothing then
                                give back {ok: no, branches: []}
                            end
                        end
                        set zx_rxpp_node to {kind: "repeat", child: zx_rxpp_node, min: zx_rxpp_qres.min, max: zx_rxpp_qres.max}
                        set zx_rxpp_parent.complex to yes
                    end
                end
                if zx_rxpp_node.kind is "group" and zx_rxpp_node.complex is yes then
                    set zx_rxpp_parent.complex to yes
                end
                set zx_rxpp_parent.current to push(zx_rxpp_parent.current, zx_rxpp_node)
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, zx_rxpp_parent)
            else if zx_rxpp_ch is "*" or zx_rxpp_ch is "+" or zx_rxpp_ch is "?" or zx_rxpp_ch is "{" or zx_rxpp_ch is "}" or zx_rxpp_ch is "]" then
                give back {ok: no, branches: []}
            else
                set zx_rxpp_node to nothing
                set zx_rxpp_pos_next to zx_rxpp_pos + 1
                if zx_rxpp_ch is "^" then
                    set zx_rxpp_node to {kind: "anchor_start"}
                else if zx_rxpp_ch is "$" then
                    set zx_rxpp_node to {kind: "anchor_end"}
                else if zx_rxpp_ch is "." then
                    set zx_rxpp_node to {kind: "any"}
                else if zx_rxpp_ch is "[" then
                    set zx_rxpp_cres to zx_rx_parse_class_node(zx_rxpp_pattern, zx_rxpp_pos)
                    if zx_rxpp_cres.ok is no then
                        give back {ok: no, branches: []}
                    end
                    set zx_rxpp_node to zx_rxpp_cres.node
                    set zx_rxpp_pos_next to zx_rxpp_cres.pos
                else if zx_rxpp_ch is BACKSLASH_TEXT then
                    set zx_rxpp_eres to zx_rx_parse_escape_node(zx_rxpp_pattern, zx_rxpp_pos)
                    if zx_rxpp_eres.ok is no then
                        give back {ok: no, branches: []}
                    end
                    set zx_rxpp_node to zx_rxpp_eres.node
                    set zx_rxpp_pos_next to zx_rxpp_eres.pos
                else
                    set zx_rxpp_node to {kind: "literal", ch: zx_rxpp_ch}
                end
                set zx_rxpp_pos to zx_rxpp_pos_next
                if zx_rxpp_pos < zx_rxpp_len then
                    set zx_rxpp_nextc to zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)
                    if text.index_of("*+?{", zx_rxpp_nextc) is not nothing then
                        if zx_rxpp_node.kind is "anchor_start" or zx_rxpp_node.kind is "anchor_end" or zx_rxpp_node.kind is "anchor_boundary" or zx_rxpp_node.kind is "anchor_nonboundary" then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_qres to zx_rx_parse_quant({pattern: zx_rxpp_pattern, length: zx_rxpp_len, pos: zx_rxpp_pos})
                        if zx_rxpp_qres.ok is no then
                            give back {ok: no, branches: []}
                        end
                        set zx_rxpp_pos to zx_rxpp_qres.state.pos
                        set zx_rxpp_quants to zx_rxpp_quants + 1
                        if zx_rxpp_quants > MAX_REGEX_QUANTIFIERS then
                            give back {ok: no, branches: []}
                        end
                        if zx_rxpp_pos < zx_rxpp_len then
                            if text.index_of("*+?{", zx_char_at(zx_rxpp_pattern, zx_rxpp_pos)) is not nothing then
                                give back {ok: no, branches: []}
                            end
                        end
                        set zx_rxpp_node to {kind: "repeat", child: zx_rxpp_node, min: zx_rxpp_qres.min, max: zx_rxpp_qres.max}
                        set zx_rxpp_ctx.complex to yes
                    end
                end
                set zx_rxpp_ctx.current to push(zx_rxpp_ctx.current, zx_rxpp_node)
                set zx_rxpp_frames to collections.put(zx_rxpp_frames, zx_rxpp_depth, zx_rxpp_ctx)
            end
        end
        if zx_rxpp_depth is not 0 then
            give back {ok: no, branches: []}
        end
        set zx_rxpp_root to collections.get(zx_rxpp_frames, 0).value
        if length(zx_rxpp_root.current) is 0 then
            give back {ok: no, branches: []}
        end
        set zx_rxpp_branches to push(zx_rxpp_root.branches, zx_rxpp_root.current)
        give back {ok: yes, branches: zx_rxpp_branches}
    end
    to zx_nfa_put(zx_np_states, zx_np_states_count, zx_np_state)
        // states are stored in a dictionary keyed by integer id so records can
        // be patched without relying on mutable list element assignment.
        give back {states: collections.put(zx_np_states, zx_np_states_count, zx_np_state), id: zx_np_states_count, count: zx_np_states_count + 1}
    end
    to zx_nfa_patch(zx_npat_states, zx_npat_outs, zx_npat_target)
        set zx_npat_s to zx_npat_states
        for each zx_npat_out in zx_npat_outs
            if is_record(zx_npat_out) then
                set zx_npat_id to zx_get(zx_npat_out, "id", nothing)
                if is_number(zx_npat_id) then
                    set zx_npat_state to collections.get(zx_npat_s, zx_npat_id).value
                    if is_record(zx_npat_state) then
                        set zx_npat_state.next to zx_npat_target
                        set zx_npat_s to collections.put(zx_npat_s, zx_npat_id, zx_npat_state)
                    end
                end
            end
        end
        give back zx_npat_s
    end
    to zx_rx_compile_with_budget(zx_rxcb_pattern, zx_rxcb_budget)
        set zx_rxcb_b to zx_rxcb_budget
        if not is_text(zx_rxcb_pattern) then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        // Charge parse/compile cost before touching the pattern so malformed
        // or oversized expressions consume shared aggregate budget too.
        set zx_rxcb_pre to zx_budget_steps_copy(zx_rxcb_b, length(zx_rxcb_pattern) * 16 + 32)
        set zx_rxcb_b to zx_rxcb_pre.budget
        if zx_rxcb_pre.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_pbytes to zx_budget_bytes_copy(zx_rxcb_b, zx_byte_length(zx_rxcb_pattern) + 32)
        set zx_rxcb_b to zx_rxcb_pbytes.budget
        if zx_rxcb_pbytes.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_parsed to zx_rx_parse_pattern(zx_rxcb_pattern)
        if zx_rxcb_parsed.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_states to collections.defaultdict(nothing)
        set zx_rxcb_state_count to 0
        set zx_rxcb_fstack to collections.defaultdict(nothing)
        set zx_rxcb_sp to 0
        set zx_rxcb_tasks to collections.defaultdict(nothing)
        set zx_rxcb_tsp to 0
        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, 0, {op: "branches", branches: zx_rxcb_parsed.branches})
        set zx_rxcb_tsp to 1
        set zx_rxcb_failed to no
        while zx_rxcb_tsp > 0 and zx_rxcb_failed is no
            set zx_rxcb_tsp to zx_rxcb_tsp - 1
            set zx_rxcb_task to collections.get(zx_rxcb_tasks, zx_rxcb_tsp).value
            set zx_rxcb_op to zx_get(zx_rxcb_task, "op", "")
            if zx_rxcb_op is "branches" then
                set zx_rxcb_brs to zx_rxcb_task.branches
                if length(zx_rxcb_brs) is 0 then
                    set zx_rxcb_failed to yes
                else
                    if length(zx_rxcb_brs) > 1 then
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_alt", count: length(zx_rxcb_brs)})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                    end
                    set zx_rxcb_bi to length(zx_rxcb_brs) - 1
                    while zx_rxcb_bi >= 0
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "branch", nodes: zx_rxcb_brs[zx_rxcb_bi]})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_bi to zx_rxcb_bi - 1
                    end
                end
            else if zx_rxcb_op is "branch" then
                set zx_rxcb_nodes to zx_rxcb_task.nodes
                if length(zx_rxcb_nodes) is 0 then
                    set zx_rxcb_failed to yes
                else
                    if length(zx_rxcb_nodes) > 1 then
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_cat", count: length(zx_rxcb_nodes)})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                    end
                    set zx_rxcb_ni to length(zx_rxcb_nodes) - 1
                    while zx_rxcb_ni >= 0
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_nodes[zx_rxcb_ni]})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_ni to zx_rxcb_ni - 1
                    end
                end
            else if zx_rxcb_op is "node" then
                set zx_rxcb_node to zx_rxcb_task.node
                set zx_rxcb_kind to zx_rxcb_node.kind
                if zx_rxcb_kind is "group" then
                    set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "branches", branches: zx_rxcb_node.branches})
                    set zx_rxcb_tsp to zx_rxcb_tsp + 1
                else if zx_rxcb_kind is "repeat" then
                    set zx_rxcb_min to zx_rxcb_node.min
                    set zx_rxcb_max to zx_rxcb_node.max
                    set zx_rxcb_child to zx_rxcb_node.child
                    if zx_rxcb_max >= 0 then
                        if zx_rxcb_max is 0 then
                            set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_empty"})
                            set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        else
                            if zx_rxcb_max > 1 then
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_cat", count: zx_rxcb_max})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                            end
                            set zx_rxcb_opt_count to zx_rxcb_max - zx_rxcb_min
                            set zx_rxcb_oi to 0
                            while zx_rxcb_oi < zx_rxcb_opt_count
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_optional"})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                                set zx_rxcb_oi to zx_rxcb_oi + 1
                            end
                            set zx_rxcb_mi to 0
                            while zx_rxcb_mi < zx_rxcb_min
                                set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                                set zx_rxcb_tsp to zx_rxcb_tsp + 1
                                set zx_rxcb_mi to zx_rxcb_mi + 1
                            end
                        end
                    else
                        set zx_rxcb_pieces to zx_rxcb_min + 1
                        if zx_rxcb_pieces > 1 then
                            set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_cat", count: zx_rxcb_pieces})
                            set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        end
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "post_star"})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                        set zx_rxcb_tsp to zx_rxcb_tsp + 1
                        set zx_rxcb_mi to 0
                        while zx_rxcb_mi < zx_rxcb_min
                            set zx_rxcb_tasks to collections.put(zx_rxcb_tasks, zx_rxcb_tsp, {op: "node", node: zx_rxcb_child})
                            set zx_rxcb_tsp to zx_rxcb_tsp + 1
                            set zx_rxcb_mi to zx_rxcb_mi + 1
                        end
                    end
                else
                    set zx_rxcb_state to {kind: zx_rxcb_kind, next: -1}
                    if zx_rxcb_kind is "literal" then
                        set zx_rxcb_state.ch to zx_rxcb_node.ch
                    else if zx_rxcb_kind is "class" then
                        set zx_rxcb_state.raw to zx_rxcb_node.raw
                    else if zx_rxcb_kind is "escape" then
                        set zx_rxcb_state.code to zx_rxcb_node.code
                    end
                    set zx_rxcb_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, zx_rxcb_state)
                    set zx_rxcb_states to zx_rxcb_put.states
                    set zx_rxcb_state_count to zx_rxcb_put.count
                    if zx_rxcb_state_count > MAX_REGEX_NFA_STATES then
                        set zx_rxcb_failed to yes
                    else
                        set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_put.id, outs: [{id: zx_rxcb_put.id}]})
                        set zx_rxcb_sp to zx_rxcb_sp + 1
                    end
                end
            else if zx_rxcb_op is "post_cat" then
                set zx_rxcb_count to zx_rxcb_task.count
                if zx_rxcb_count > 1 then
                    if zx_rxcb_sp < zx_rxcb_count then
                        set zx_rxcb_failed to yes
                    else
                        set zx_rxcb_base to zx_rxcb_sp - zx_rxcb_count
                        set zx_rxcb_fi to 0
                        while zx_rxcb_fi < zx_rxcb_count - 1
                            set zx_rxcb_fa to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_fi).value
                            set zx_rxcb_fb to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_fi + 1).value
                            set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_fb.start)
                            set zx_rxcb_fi to zx_rxcb_fi + 1
                        end
                        set zx_rxcb_f_first to collections.get(zx_rxcb_fstack, zx_rxcb_base).value
                        set zx_rxcb_f_last to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_count - 1).value
                        set zx_rxcb_sp to zx_rxcb_base
                        set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_f_first.start, outs: zx_rxcb_f_last.outs})
                        set zx_rxcb_sp to zx_rxcb_sp + 1
                    end
                end
            else if zx_rxcb_op is "post_alt" then
                set zx_rxcb_count to zx_rxcb_task.count
                if zx_rxcb_sp < zx_rxcb_count or zx_rxcb_count < 1 then
                    set zx_rxcb_failed to yes
                else
                    set zx_rxcb_base to zx_rxcb_sp - zx_rxcb_count
                    set zx_rxcb_exit_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "epsilon", next: -1})
                    set zx_rxcb_states to zx_rxcb_exit_put.states
                    set zx_rxcb_state_count to zx_rxcb_exit_put.count
                    set zx_rxcb_targets to []
                    set zx_rxcb_fi to 0
                    while zx_rxcb_fi < zx_rxcb_count
                        set zx_rxcb_fa to collections.get(zx_rxcb_fstack, zx_rxcb_base + zx_rxcb_fi).value
                        set zx_rxcb_targets to push(zx_rxcb_targets, zx_rxcb_fa.start)
                        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_exit_put.id)
                        set zx_rxcb_fi to zx_rxcb_fi + 1
                    end
                    set zx_rxcb_alt_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "split", targets: zx_rxcb_targets})
                    set zx_rxcb_states to zx_rxcb_alt_put.states
                    set zx_rxcb_state_count to zx_rxcb_alt_put.count
                    set zx_rxcb_sp to zx_rxcb_base
                    set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_alt_put.id, outs: [{id: zx_rxcb_exit_put.id}]})
                    set zx_rxcb_sp to zx_rxcb_sp + 1
                    if zx_rxcb_state_count > MAX_REGEX_NFA_STATES then
                        set zx_rxcb_failed to yes
                    end
                end
            else if zx_rxcb_op is "post_optional" or zx_rxcb_op is "post_star" then
                if zx_rxcb_sp < 1 then
                    set zx_rxcb_failed to yes
                else
                    set zx_rxcb_sp to zx_rxcb_sp - 1
                    set zx_rxcb_fa to collections.get(zx_rxcb_fstack, zx_rxcb_sp).value
                    set zx_rxcb_exit_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "epsilon", next: -1})
                    set zx_rxcb_states to zx_rxcb_exit_put.states
                    set zx_rxcb_state_count to zx_rxcb_exit_put.count
                    set zx_rxcb_split_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "split", targets: [zx_rxcb_fa.start, zx_rxcb_exit_put.id]})
                    set zx_rxcb_states to zx_rxcb_split_put.states
                    set zx_rxcb_state_count to zx_rxcb_split_put.count
                    if zx_rxcb_op is "post_star" then
                        // Both a completed iteration and the skip path reach the
                        // split: it either repeats the child or exits. Optional
                        // skips directly to exit and only falls through on match.
                        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_split_put.id)
                    else
                        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_fa.outs, zx_rxcb_exit_put.id)
                    end
                    set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_split_put.id, outs: [{id: zx_rxcb_exit_put.id}]})
                    set zx_rxcb_sp to zx_rxcb_sp + 1
                    if zx_rxcb_state_count > MAX_REGEX_NFA_STATES then
                        set zx_rxcb_failed to yes
                    end
                end
            else if zx_rxcb_op is "post_empty" then
                set zx_rxcb_empty_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "epsilon", next: -1})
                set zx_rxcb_states to zx_rxcb_empty_put.states
                set zx_rxcb_state_count to zx_rxcb_empty_put.count
                set zx_rxcb_fstack to collections.put(zx_rxcb_fstack, zx_rxcb_sp, {start: zx_rxcb_empty_put.id, outs: [{id: zx_rxcb_empty_put.id}]})
                set zx_rxcb_sp to zx_rxcb_sp + 1
            end
        end
        if zx_rxcb_failed is yes or zx_rxcb_sp is not 1 then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        set zx_rxcb_root to collections.get(zx_rxcb_fstack, 0).value
        set zx_rxcb_match_put to zx_nfa_put(zx_rxcb_states, zx_rxcb_state_count, {kind: "match", next: -1})
        set zx_rxcb_states to zx_rxcb_match_put.states
        set zx_rxcb_state_count to zx_rxcb_match_put.count
        set zx_rxcb_states to zx_nfa_patch(zx_rxcb_states, zx_rxcb_root.outs, zx_rxcb_match_put.id)
        set zx_rxcb_prefix to ""
        if length(zx_rxcb_parsed.branches) is 1 then
            for each zx_rxcb_node in zx_rxcb_parsed.branches[0]
                if zx_rxcb_node.kind is "literal" then
                    set zx_rxcb_prefix to zx_rxcb_prefix + zx_rxcb_node.ch
                else
                    break
                end
            end
        end
        set zx_rxcb_anchored to yes
        for each zx_rxcb_br in zx_rxcb_parsed.branches
            if length(zx_rxcb_br) is 0 then
                set zx_rxcb_anchored to no
            else if zx_rxcb_br[0].kind is not "anchor_start" then
                set zx_rxcb_anchored to no
            end
        end
        set zx_rxcb_required to []
        if length(zx_rxcb_parsed.branches) is 1 then
            for each zx_rxcb_reqnode in zx_rxcb_parsed.branches[0]
                if zx_rxcb_reqnode.kind is "literal" then
                    set zx_rxcb_required to push(zx_rxcb_required, zx_rxcb_reqnode.ch)
                end
            end
        end
        set zx_rxcb_cost to zx_budget_steps_copy(zx_rxcb_b, zx_rxcb_state_count)
        set zx_rxcb_b to zx_rxcb_cost.budget
        if zx_rxcb_cost.ok is no then
            give back {ok: no, states: collections.defaultdict(nothing), start: -1, prefix: "", anchored: no, budget: zx_rxcb_b}
        end
        give back {ok: yes, states: zx_rxcb_states, start: zx_rxcb_root.start, prefix: zx_rxcb_prefix, anchored: zx_rxcb_anchored, required: zx_rxcb_required, state_count: zx_rxcb_state_count, budget: zx_rxcb_b}
    end
    to zx_regex_pattern_safe_budget(zx_rspb_pattern, zx_rspb_budget)
        set zx_rspb_b to zx_rspb_budget
        if not is_text(zx_rspb_pattern) then
            give back {safe: no, state_count: 0, budget: zx_rspb_b}
        end
        set zx_rspb_compiled to zx_rx_compile_with_budget(zx_rspb_pattern, zx_rspb_b)
        set zx_rspb_count to 0
        if zx_rspb_compiled.ok is yes then
            set zx_rspb_count to zx_rspb_compiled.state_count
        end
        give back {safe: zx_rspb_compiled.ok, state_count: zx_rspb_count, budget: zx_rspb_compiled.budget}
    end
    to zx_regex_pattern_safe(zx_rs_pattern)
        set zx_rs_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_rs_safe to zx_regex_pattern_safe_budget(zx_rs_pattern, zx_rs_budget)
        give back zx_rs_safe.safe
    end
    to zx_is_word_char(zx_iwc_ch)
        if not is_text(zx_iwc_ch) or zx_iwc_ch is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", zx_iwc_ch) is not nothing then
            give back yes
        end
        give back no
    end
    to zx_rx_escape_match(zx_rxem_code, zx_rxem_ch)
        if not is_text(zx_rxem_ch) or zx_rxem_ch is "" then
            give back no
        end
        set zx_rxem_hit to no
        if zx_rxem_code is "d" or zx_rxem_code is "D" then
            if text.index_of("0123456789", zx_rxem_ch) is not nothing then
                set zx_rxem_hit to yes
            end
            if zx_rxem_code is "D" then
                give back zx_rxem_hit is no
            end
            give back zx_rxem_hit
        end
        if zx_rxem_code is "w" or zx_rxem_code is "W" then
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", zx_rxem_ch) is not nothing then
                set zx_rxem_hit to yes
            end
            if zx_rxem_code is "W" then
                give back zx_rxem_hit is no
            end
            give back zx_rxem_hit
        end
        if zx_rxem_code is "s" or zx_rxem_code is "S" then
            if zx_rxem_ch is " " or zx_rxem_ch is NEWLINE_TEXT or zx_rxem_ch is CR_TEXT or zx_rxem_ch is bytes.text([9]) then
                set zx_rxem_hit to yes
            end
            if zx_rxem_code is "S" then
                give back zx_rxem_hit is no
            end
            give back zx_rxem_hit
        end
        give back no
    end
    to zx_regex_class_match_charged(zx_rcc_class, zx_rcc_ch, zx_rcc_ci, zx_rcc_budget)
        set zx_rcc_b to zx_rcc_budget
        if not is_text(zx_rcc_class) or not is_text(zx_rcc_ch) or zx_rcc_ch is "" or length(zx_rcc_class) < 3 then
            give back {hit: no, budget: zx_rcc_b}
        end
        if text.starts_with(zx_rcc_class, "[") is no or text.ends_with(zx_rcc_class, "]") is no then
            give back {hit: no, budget: zx_rcc_b}
        end
        set zx_rcc_inner to text.slice(zx_rcc_class, 1, length(zx_rcc_class) - 2)
        set zx_rcc_negate to no
        if text.starts_with(zx_rcc_inner, "^") then
            set zx_rcc_negate to yes
            set zx_rcc_inner to text.slice(zx_rcc_inner, 1, length(zx_rcc_inner) - 1)
        end
        if zx_rcc_inner is "" then
            give back {hit: no, budget: zx_rcc_b}
        end
        set zx_rcc_hit to no
        set zx_rcc_i to 0
        while zx_rcc_i < length(zx_rcc_inner)
            // Charge each inspected class element (and extra for codepoint /
            // case-fold / escape work) so a large class cannot amplify CPU
            // beyond the caller's shared budget.
            set zx_rcc_st to zx_budget_steps_copy(zx_rcc_b, 4)
            set zx_rcc_b to zx_rcc_st.budget
            if zx_rcc_st.ok is no then
                give back {hit: no, budget: zx_rcc_b}
            end
            set zx_rcc_c to zx_char_at(zx_rcc_inner, zx_rcc_i)
            if zx_rcc_c is BACKSLASH_TEXT then
                if zx_rcc_i + 1 >= length(zx_rcc_inner) then
                    give back {hit: no, budget: zx_rcc_b}
                end
                set zx_rcc_code to zx_char_at(zx_rcc_inner, zx_rcc_i + 1)
                set zx_rcc_esc_st to zx_budget_steps_copy(zx_rcc_b, 4)
                set zx_rcc_b to zx_rcc_esc_st.budget
                if zx_rcc_esc_st.ok is no then
                    give back {hit: no, budget: zx_rcc_b}
                end
                if text.index_of("dDwWsS", zx_rcc_code) is not nothing then
                    if zx_rx_escape_match(zx_rcc_code, zx_rcc_ch) is yes then
                        set zx_rcc_hit to yes
                    end
                else
                    if zx_rcc_ch is zx_rcc_code then
                        set zx_rcc_hit to yes
                    else if zx_rcc_ci is yes and text.lowercase(zx_rcc_ch) is text.lowercase(zx_rcc_code) then
                        set zx_rcc_hit to yes
                    end
                end
                set zx_rcc_i to zx_rcc_i + 2
            else if zx_rcc_i + 2 < length(zx_rcc_inner) and zx_char_at(zx_rcc_inner, zx_rcc_i + 1) is "-" then
                set zx_rcc_range_st to zx_budget_steps_copy(zx_rcc_b, 12)
                set zx_rcc_b to zx_rcc_range_st.budget
                if zx_rcc_range_st.ok is no then
                    give back {hit: no, budget: zx_rcc_b}
                end
                set zx_rcc_hi to zx_char_at(zx_rcc_inner, zx_rcc_i + 2)
                set zx_rcc_cp to zx_utf8_codepoint(zx_rcc_ch)
                set zx_rcc_lo_cp to zx_utf8_codepoint(zx_rcc_c)
                set zx_rcc_hi_cp to zx_utf8_codepoint(zx_rcc_hi)
                set zx_rcc_in_range to no
                if zx_rcc_cp >= zx_rcc_lo_cp and zx_rcc_cp <= zx_rcc_hi_cp then
                    set zx_rcc_in_range to yes
                end
                if zx_rcc_ci is yes and zx_rcc_in_range is no then
                    set zx_rcc_lcp to zx_utf8_codepoint(text.lowercase(zx_rcc_ch))
                    set zx_rcc_lo_lcp to zx_utf8_codepoint(text.lowercase(zx_rcc_c))
                    set zx_rcc_hi_lcp to zx_utf8_codepoint(text.lowercase(zx_rcc_hi))
                    if zx_rcc_lcp >= zx_rcc_lo_lcp and zx_rcc_lcp <= zx_rcc_hi_lcp then
                        set zx_rcc_in_range to yes
                    end
                end
                if zx_rcc_in_range is yes then
                    set zx_rcc_hit to yes
                end
                set zx_rcc_i to zx_rcc_i + 3
            else
                if zx_rcc_ch is zx_rcc_c then
                    set zx_rcc_hit to yes
                else if zx_rcc_ci is yes and text.lowercase(zx_rcc_ch) is text.lowercase(zx_rcc_c) then
                    set zx_rcc_hit to yes
                end
                set zx_rcc_i to zx_rcc_i + 1
            end
        end
        if zx_rcc_negate is yes then
            give back {hit: zx_rcc_hit is no, budget: zx_rcc_b}
        end
        give back {hit: zx_rcc_hit, budget: zx_rcc_b}
    end
    to zx_regex_class_match_budget(zx_rcmb_class, zx_rcmb_ch, zx_rcmb_ci)
        set zx_rcmb_b to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_rcmb_res to zx_regex_class_match_charged(zx_rcmb_class, zx_rcmb_ch, zx_rcmb_ci, zx_rcmb_b)
        give back zx_rcmb_res.hit
    end
    to zx_regex_class_match(zx_rcm_class, zx_rcm_ch)
        give back zx_regex_class_match_budget(zx_rcm_class, zx_rcm_ch, no)
    end
    to zx_rx_epsilon_closure_budget(zx_rxec_states, zx_rxec_active, zx_rxec_pos, zx_rxec_tlen, zx_rxec_text, zx_rxec_budget)
        set zx_rxec_b to zx_rxec_budget
        set zx_rxec_seen to collections.defaultdict(no)
        set zx_rxec_queue to zx_rxec_active
        set zx_rxec_qidx to 0
        set zx_rxec_out to []
        set zx_rxec_matched to no
        while zx_rxec_qidx < length(zx_rxec_queue)
            if zx_rxec_b.exhausted is yes then
                break
            end
            set zx_rxec_id to zx_rxec_queue[zx_rxec_qidx]
            set zx_rxec_qidx to zx_rxec_qidx + 1
            set zx_rxec_seen_already to yes
            if is_number(zx_rxec_id) then
                if collections.get(zx_rxec_seen, zx_rxec_id).value is not yes then
                    set zx_rxec_seen_already to no
                end
            end
            if zx_rxec_seen_already is no then
                set zx_rxec_seen to collections.put(zx_rxec_seen, zx_rxec_id, yes)
                set zx_rxec_next_steps to zx_rxec_b.steps + 4
                set zx_rxec_b.steps to zx_rxec_next_steps
                if zx_rxec_next_steps > zx_rxec_b.max_steps then
                    set zx_rxec_b.exhausted to yes
                    break
                end
                set zx_rxec_node to collections.get(zx_rxec_states, zx_rxec_id).value
                if is_record(zx_rxec_node) then
                    set zx_rxec_kind to zx_rxec_node.kind
                    if zx_rxec_kind is "epsilon" then
                        set zx_rxec_nxt to zx_rxec_node.next
                        if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                            set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                        end
                    else if zx_rxec_kind is "split" then
                        set zx_rxec_targets to zx_rxec_node.targets
                        if is_list(zx_rxec_targets) then
                            for each zx_rxec_t in zx_rxec_targets
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_t)
                            end
                        end
                    else if zx_rxec_kind is "anchor_start" then
                        if zx_rxec_pos is 0 then
                            set zx_rxec_nxt to zx_rxec_node.next
                            if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                            end
                        end
                    else if zx_rxec_kind is "anchor_end" then
                        if zx_rxec_pos is zx_rxec_tlen then
                            set zx_rxec_nxt to zx_rxec_node.next
                            if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                            end
                        end
                    else if zx_rxec_kind is "anchor_boundary" or zx_rxec_kind is "anchor_nonboundary" then
                        set zx_rxec_prev to ""
                        if zx_rxec_pos > 0 then
                            set zx_rxec_prev to zx_char_at(zx_rxec_text, zx_rxec_pos - 1)
                        end
                        set zx_rxec_next to ""
                        if zx_rxec_pos < zx_rxec_tlen then
                            set zx_rxec_next to zx_char_at(zx_rxec_text, zx_rxec_pos)
                        end
                        set zx_rxec_pw to zx_is_word_char(zx_rxec_prev)
                        set zx_rxec_nw to zx_is_word_char(zx_rxec_next)
                        set zx_rxec_boundary to zx_rxec_pw is not zx_rxec_nw
                        set zx_rxec_pass to no
                        if zx_rxec_kind is "anchor_boundary" and zx_rxec_boundary is yes then
                            set zx_rxec_pass to yes
                        end
                        if zx_rxec_kind is "anchor_nonboundary" and zx_rxec_boundary is no then
                            set zx_rxec_pass to yes
                        end
                        if zx_rxec_pass is yes then
                            set zx_rxec_nxt to zx_rxec_node.next
                            if is_number(zx_rxec_nxt) and zx_rxec_nxt >= 0 then
                                set zx_rxec_queue to push(zx_rxec_queue, zx_rxec_nxt)
                            end
                        end
                    else if zx_rxec_kind is "match" then
                        set zx_rxec_matched to yes
                    else
                        set zx_rxec_out to push(zx_rxec_out, zx_rxec_id)
                    end
                end
            end
        end
        give back {active: zx_rxec_out, matched: zx_rxec_matched, budget: zx_rxec_b}
    end
    to zx_rx_search_compiled_ci(zx_rxsc_states, zx_rxsc_start, zx_rxsc_text, zx_rxsc_budget, zx_rxsc_anchored, zx_rxsc_ci)
        set zx_rxsc_b to zx_rxsc_budget
        set zx_rxsc_tlen to length(zx_rxsc_text)
        set zx_rxsc_pos to 0
        set zx_rxsc_active to []
        set zx_rxsc_found to no
        while zx_rxsc_pos <= zx_rxsc_tlen
            if zx_rxsc_b.exhausted is yes then
                break
            end
            set zx_rxsc_seeds to zx_rxsc_active
            if zx_rxsc_pos is 0 or (zx_rxsc_anchored is no and zx_rxsc_pos > 0) then
                set zx_rxsc_seeds to push(zx_rxsc_seeds, zx_rxsc_start)
            end
            if length(zx_rxsc_seeds) is 0 then
                break
            end
            set zx_rxsc_cl to zx_rx_epsilon_closure_budget(zx_rxsc_states, zx_rxsc_seeds, zx_rxsc_pos, zx_rxsc_tlen, zx_rxsc_text, zx_rxsc_b)
            set zx_rxsc_b to zx_rxsc_cl.budget
            if zx_rxsc_b.exhausted is yes then
                break
            end
            if zx_rxsc_cl.matched is yes then
                set zx_rxsc_found to yes
                break
            end
            if zx_rxsc_pos is zx_rxsc_tlen then
                break
            end
            set zx_rxsc_ch to zx_char_at(zx_rxsc_text, zx_rxsc_pos)
            set zx_rxsc_next to []
            for each zx_rxsc_id in zx_rxsc_cl.active
                set zx_rxsc_next_steps to zx_rxsc_b.steps + 4
                set zx_rxsc_b.steps to zx_rxsc_next_steps
                if zx_rxsc_next_steps > zx_rxsc_b.max_steps then
                    set zx_rxsc_b.exhausted to yes
                    break
                end
                set zx_rxsc_node to collections.get(zx_rxsc_states, zx_rxsc_id).value
                if is_record(zx_rxsc_node) then
                    set zx_rxsc_kind to zx_rxsc_node.kind
                    set zx_rxsc_hit to no
                    if zx_rxsc_kind is "literal" then
                        set zx_rxsc_lit to zx_rxsc_node.ch
                        if zx_rxsc_ch is zx_rxsc_lit then
                            set zx_rxsc_hit to yes
                        else if zx_rxsc_ci is yes and text.lowercase(zx_rxsc_ch) is text.lowercase(zx_rxsc_lit) then
                            set zx_rxsc_hit to yes
                        end
                    else if zx_rxsc_kind is "any" then
                        set zx_rxsc_hit to yes
                    else if zx_rxsc_kind is "class" then
                        set zx_rxsc_cls to zx_regex_class_match_charged(zx_rxsc_node.raw, zx_rxsc_ch, zx_rxsc_ci, zx_rxsc_b)
                        set zx_rxsc_b to zx_rxsc_cls.budget
                        if zx_rxsc_cls.hit is yes then
                            set zx_rxsc_hit to yes
                        end
                        if zx_rxsc_b.exhausted is yes then
                            break
                        end
                    else if zx_rxsc_kind is "escape" then
                        if zx_rx_escape_match(zx_rxsc_node.code, zx_rxsc_ch) is yes then
                            set zx_rxsc_hit to yes
                        end
                    end
                    if zx_rxsc_hit is yes then
                        set zx_rxsc_nxt to zx_rxsc_node.next
                        if is_number(zx_rxsc_nxt) and zx_rxsc_nxt >= 0 then
                            set zx_rxsc_next to push(zx_rxsc_next, zx_rxsc_nxt)
                        end
                    end
                end
            end
            set zx_rxsc_pos to zx_rxsc_pos + 1
            set zx_rxsc_active to zx_rxsc_next
        end
        give back {matched: zx_rxsc_found, budget: zx_rxsc_b}
    end
    to zx_rx_seed_positions(zx_rxsp_text, zx_rxsp_compiled)
        set zx_rxsp_tlen to length(zx_rxsp_text)
        if zx_rxsp_compiled.anchored is yes then
            give back [0]
        end
        set zx_rxsp_prefix to zx_rxsp_compiled.prefix
        if zx_rxsp_prefix is not "" then
            set zx_rxsp_seeds to []
            set zx_rxsp_remaining to zx_rxsp_text
            set zx_rxsp_offset to 0
            while length(zx_rxsp_remaining) > 0
                set zx_rxsp_idx to text.index_of(zx_rxsp_remaining, zx_rxsp_prefix)
                if zx_rxsp_idx is nothing then
                    break
                end
                set zx_rxsp_actual to zx_rxsp_offset + zx_rxsp_idx
                set zx_rxsp_seeds to push(zx_rxsp_seeds, zx_rxsp_actual)
                set zx_rxsp_step to zx_rxsp_idx + 1
                if zx_rxsp_step >= length(zx_rxsp_remaining) then
                    break
                end
                set zx_rxsp_remaining to text.slice(zx_rxsp_remaining, zx_rxsp_step, length(zx_rxsp_remaining) - zx_rxsp_step)
                set zx_rxsp_offset to zx_rxsp_actual + 1
            end
            give back zx_rxsp_seeds
        end
        set zx_rxsp_seeds to []
        set zx_rxsp_i to 0
        while zx_rxsp_i <= zx_rxsp_tlen
            set zx_rxsp_seeds to push(zx_rxsp_seeds, zx_rxsp_i)
            set zx_rxsp_i to zx_rxsp_i + 1
        end
        give back zx_rxsp_seeds
    end
    to zx_regex_match_budget_ci(zx_rmbc_text, zx_rmbc_pattern, zx_rmbc_budget, zx_rmbc_ci)
        set zx_rmbc_b to zx_rmbc_budget
        if not is_text(zx_rmbc_text) or not is_text(zx_rmbc_pattern) then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        if zx_byte_length(zx_rmbc_text) > MAX_PATH_LENGTH then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_bytes to zx_budget_bytes_copy(zx_rmbc_b, zx_byte_length(zx_rmbc_text) + zx_byte_length(zx_rmbc_pattern) + 64)
        set zx_rmbc_b to zx_rmbc_bytes.budget
        if zx_rmbc_bytes.ok is no then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_estimate to (length(zx_rmbc_text) + 1) + length(zx_rmbc_pattern) * 16 + 32
        if zx_rmbc_estimate < 8 then
            set zx_rmbc_estimate to 8
        end
        set zx_rmbc_steps to zx_budget_steps_copy(zx_rmbc_b, zx_rmbc_estimate)
        set zx_rmbc_b to zx_rmbc_steps.budget
        if zx_rmbc_steps.ok is no then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_compiled to zx_rx_compile_with_budget(zx_rmbc_pattern, zx_rmbc_b)
        set zx_rmbc_b to zx_rmbc_compiled.budget
        if zx_rmbc_compiled.ok is no then
            give back {match: no, ok: no, budget: zx_rmbc_b}
        end
        set zx_rmbc_required to zx_rmbc_compiled.required
        if is_list(zx_rmbc_required) and length(zx_rmbc_required) > 0 then
            // Every top-level literal outside repetitions is mandatory. Charge
            // the prefilter scan as ordinary work so missing-literal shortcuts
            // remain subject to the shared aggregate budget and fail closed.
            set zx_rmbc_pre_cost to (length(zx_rmbc_text) + 1) * length(zx_rmbc_required) * 8
            set zx_rmbc_pre_res to zx_budget_steps_copy(zx_rmbc_b, zx_rmbc_pre_cost)
            set zx_rmbc_b to zx_rmbc_pre_res.budget
            if zx_rmbc_pre_res.ok is no then
                give back {match: no, ok: no, budget: zx_rmbc_b}
            end
            for each zx_rmbc_req in zx_rmbc_required
                set zx_rmbc_req_hit to no
                if zx_rmbc_ci is yes then
                    if text.contains(text.lowercase(zx_rmbc_text), text.lowercase(zx_rmbc_req)) then
                        set zx_rmbc_req_hit to yes
                    end
                else
                    if text.contains(zx_rmbc_text, zx_rmbc_req) then
                        set zx_rmbc_req_hit to yes
                    end
                end
                if zx_rmbc_req_hit is no then
                    give back {match: no, ok: yes, budget: zx_rmbc_b}
                end
            end
        end
        set zx_rmbc_run to zx_rx_search_compiled_ci(zx_rmbc_compiled.states, zx_rmbc_compiled.start, zx_rmbc_text, zx_rmbc_b, zx_rmbc_compiled.anchored, zx_rmbc_ci)
        set zx_rmbc_b to zx_rmbc_run.budget
        give back {match: zx_rmbc_run.matched, ok: zx_get(zx_rmbc_b, "exhausted", no) is no, budget: zx_rmbc_b}
    end
    to zx_regex_match_budget(zx_rmb_text, zx_rmb_pattern, zx_rmb_budget)
        give back zx_regex_match_budget_ci(zx_rmb_text, zx_rmb_pattern, zx_rmb_budget, no)
    end
    to zx_regex_match_safe(zx_rms_text, zx_rms_pattern)
        set zx_rms_budget to zx_work_budget_new(MAX_GLOB_STEPS, MAX_SAFE_INTEGER)
        set zx_rms_result to zx_regex_match_budget(zx_rms_text, zx_rms_pattern, zx_rms_budget)
        give back zx_rms_result.match
    end
    to zx_regex_match_ci_safe(zx_rmcis_text, zx_rmcis_pattern)
        set zx_rmcis_budget to zx_work_budget_new(MAX_GLOB_STEPS, MAX_SAFE_INTEGER)
        set zx_rmcis_result to zx_regex_match_budget_ci(zx_rmcis_text, zx_rmcis_pattern, zx_rmcis_budget, yes)
        give back zx_rmcis_result.match
    end
    to zx_prepare_exclusions_budget(zx_peb_patterns, zx_peb_budget)
        set zx_peb_out to []
        set zx_peb_b to zx_budget_clone(zx_peb_budget)
        if not is_list(zx_peb_patterns) then
            give back {prepared: zx_peb_out, budget: zx_peb_b}
        end
        set zx_peb_i to 0
        set zx_peb_cache to collections.defaultdict(nothing)
        for each zx_peb_raw in zx_peb_patterns
            if zx_peb_b.exhausted is yes then
                break
            end
            if zx_peb_i >= MAX_EXCLUDE_PATTERNS then
                set zx_peb_b.exhausted to yes
                break
            end
            set zx_peb_pat to text.trim(zx_text_or(zx_peb_raw, ""))
            if zx_peb_pat is not "" and zx_byte_length(zx_peb_pat) <= MAX_EXCLUDE_PATTERN and text.contains(zx_peb_pat, NUL_BYTE) is no and zx_text_has_control(zx_peb_pat) is no then
                set zx_peb_bres to zx_budget_bytes_copy(zx_peb_b, zx_byte_length(zx_peb_pat) + 32)
                set zx_peb_b to zx_peb_bres.budget
                if zx_peb_bres.ok is no then
                    break
                end
                set zx_peb_cached to collections.get(zx_peb_cache, zx_peb_pat).value
                if is_record(zx_peb_cached) then
                    // Reuse deterministic pattern analysis for repeated patterns
                    // while charging exactly the same compile and byte budget as
                    // a fresh compilation.
                    set zx_peb_cpbytes to zx_budget_bytes_copy(zx_peb_b, zx_byte_length(zx_peb_pat) + 32)
                    set zx_peb_b to zx_peb_cpbytes.budget
                    if zx_peb_cpbytes.ok is no then
                        break
                    end
                    set zx_peb_csteps to zx_budget_steps_copy(zx_peb_b, length(zx_peb_pat) * 16 + 32 + zx_peb_cached.state_count)
                    set zx_peb_b to zx_peb_csteps.budget
                    if zx_peb_csteps.ok is no then
                        break
                    end
                    set zx_peb_safe_ok to zx_peb_cached.safe
                else
                    set zx_peb_safe to zx_regex_pattern_safe_budget(zx_peb_pat, zx_peb_b)
                    set zx_peb_b to zx_peb_safe.budget
                    if zx_peb_b.exhausted is yes then
                        break
                    end
                    set zx_peb_safe_ok to zx_peb_safe.safe
                    set zx_peb_cache to collections.put(zx_peb_cache, zx_peb_pat, {safe: zx_peb_safe_ok, state_count: zx_peb_safe.state_count})
                end
                set zx_peb_regex to no
                if zx_peb_safe_ok is yes then
                    set zx_peb_regex to yes
                end
                set zx_peb_out to push(zx_peb_out, {pattern: zx_peb_pat, regex: zx_peb_regex})
            end
            set zx_peb_i to zx_peb_i + 1
        end
        give back {prepared: zx_peb_out, budget: zx_peb_b}
    end
    to zx_prepare_exclusions(zx_pe_patterns)
        set zx_pe_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_pe_result to zx_prepare_exclusions_budget(zx_pe_patterns, zx_pe_budget)
        give back zx_pe_result.prepared
    end
    to zx_excluded_prepared_budget(zx_epb_path, zx_epb_prepared, zx_epb_budget)
        set zx_epb_b to zx_epb_budget
        set zx_epb_clean to zx_text_or(zx_epb_path, "")
        if zx_epb_clean is "" then
            give back {excluded: no, budget: zx_epb_b}
        end
        if not is_list(zx_epb_prepared) then
            give back {excluded: no, budget: zx_epb_b}
        end
        if zx_get(zx_epb_b, "exhausted", no) is yes then
            give back {excluded: yes, budget: zx_epb_b}
        end
        for each zx_epb_item in zx_epb_prepared
            if zx_get(zx_epb_b, "exhausted", no) is yes then
                give back {excluded: yes, budget: zx_epb_b}
            end
            if is_record(zx_epb_item) then
                set zx_epb_pat to zx_get(zx_epb_item, "pattern", "")
                if zx_epb_pat is not "" then
                    set zx_epb_bres to zx_budget_bytes_copy(zx_epb_b, zx_byte_length(zx_epb_clean) + zx_byte_length(zx_epb_pat) + 64)
                    set zx_epb_b to zx_epb_bres.budget
                    if zx_epb_bres.ok is no then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    // Charge worst-case substring comparison work before the
                    // native scan; a huge path x pattern can never run
                    // unaccounted CPU amplification.
                    set zx_epb_contains_cost to (length(zx_epb_clean) + 1) * (length(zx_epb_pat) + 1)
                    set zx_epb_sres to zx_budget_steps_copy(zx_epb_b, zx_epb_contains_cost)
                    set zx_epb_b to zx_epb_sres.budget
                    if zx_epb_sres.ok is no then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    if text.contains(zx_epb_clean, zx_epb_pat) then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    set zx_epb_glob_res to zx_glob_match_budget(zx_epb_clean, zx_epb_pat, zx_epb_b)
                    set zx_epb_b to zx_epb_glob_res.budget
                    if zx_epb_glob_res.match is yes then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                    if zx_get(zx_epb_item, "regex", no) is yes then
                        set zx_epb_regex_res to zx_regex_match_budget(zx_epb_clean, zx_epb_pat, zx_epb_b)
                        set zx_epb_b to zx_epb_regex_res.budget
                        if zx_epb_regex_res.match is yes then
                            give back {excluded: yes, budget: zx_epb_b}
                        end
                    end
                    if zx_get(zx_epb_b, "exhausted", no) is yes then
                        give back {excluded: yes, budget: zx_epb_b}
                    end
                end
            end
        end
        give back {excluded: no, budget: zx_epb_b}
    end
    to zx_excluded_prepared(zx_ep_path, zx_ep_prepared)
        set zx_ep_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_ep_result to zx_excluded_prepared_budget(zx_ep_path, zx_ep_prepared, zx_ep_budget)
        give back zx_ep_result.excluded
    end
    to zx_excluded(zx_ex_path, zx_ex_patterns)
        set zx_ex_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_ex_prep to zx_prepare_exclusions_budget(zx_ex_patterns, zx_ex_budget)
        set zx_ex_budget to zx_ex_prep.budget
        set zx_ex_result to zx_excluded_prepared_budget(zx_ex_path, zx_ex_prep.prepared, zx_ex_budget)
        give back zx_ex_result.excluded
    end
    to zx_shell_quote(zx_sq_value, zx_sq_shell)
        set zx_sq_v to zx_text_or(zx_sq_value, "")
        if zx_sq_shell is SHELL_FISH then
            set zx_sq_v to text.replace(zx_sq_v, "\\", "\\\\")
            set zx_sq_v to text.replace(zx_sq_v, "'", "\\'")
        else
            set zx_sq_v to text.replace(zx_sq_v, "'", "'\\''")
        end
        give back "'" + zx_sq_v + "'"
    end

    // ---- Frecency entries and database normalization ---------------------
    to zx_normalize_entry(zx_ne_value)
        if not is_record(zx_ne_value) then
            give back nothing
        end
        set zx_ne_path to zx_get(zx_ne_value, "path", nothing)
        if not is_text(zx_ne_path) then
            give back nothing
        end
        set zx_ne_p to zx_ne_path
        if zx_ne_p is "" or text.contains(zx_ne_p, NUL_BYTE) or zx_byte_length(zx_ne_p) > MAX_PATH_LENGTH then
            give back nothing
        end
        if zx_text_has_path_control(zx_ne_p) is yes then
            give back nothing
        end
        // Database paths are absolute and already normalized so a stored
        // entry can never become a relative or traversal cd target.
        set zx_ne_norm to zx_normalize_path(zx_ne_p, {})
        if zx_ne_norm is "" or zx_ne_norm is not zx_ne_p then
            give back nothing
        end
        set zx_ne_rank_raw to zx_get(zx_ne_value, "rank", 0)
        set zx_ne_rank_int to zx_int_value(zx_ne_rank_raw)
        if zx_ne_rank_int is nothing then
            give back nothing
        end
        // Rank and timestamp are strictly non-negative bounded integers.
        // Negative, fractional, non-finite or oversized values are malformed
        // and must be rejected rather than clamped into valid zero-score data.
        if zx_ne_rank_int < 0 or zx_ne_rank_int > MAX_RANK then
            give back nothing
        end
        set zx_ne_rank to zx_ne_rank_int
        set zx_ne_last_raw to zx_get(zx_ne_value, "last_accessed", nothing)
        if zx_ne_last_raw is nothing then
            set zx_ne_last_raw to zx_get(zx_ne_value, "timestamp", 0)
        end
        set zx_ne_last_int to zx_int_value(zx_ne_last_raw)
        if zx_ne_last_int is nothing then
            give back nothing
        end
        if zx_ne_last_int < 0 or zx_ne_last_int > MAX_SAFE_INTEGER then
            give back nothing
        end
        give back {path: zx_ne_p, rank: zx_ne_rank, last_accessed: zx_ne_last_int}
    end
    to zx_find_entry(zx_fe_entries, zx_fe_path)
        if not is_list(zx_fe_entries) then
            give back nothing
        end
        for each zx_fe_entry in zx_fe_entries
            if is_record(zx_fe_entry) then
                if zx_get(zx_fe_entry, "path", "") is zx_fe_path then
                    give back zx_fe_entry
                end
            end
        end
        give back nothing
    end
    to zx_replace_entry(zx_re_entries, zx_re_entry)
        set zx_re_out to []
        set zx_re_path to zx_get(zx_re_entry, "path", "")
        for each zx_re_current in zx_re_entries
            if zx_get(zx_re_current, "path", "") is zx_re_path then
                set zx_re_out to push(zx_re_out, zx_re_entry)
            else
                set zx_re_out to push(zx_re_out, zx_re_current)
            end
        end
        give back zx_re_out
    end
    to zx_remove_entry(zx_rm_entries, zx_rm_path)
        set zx_rm_out to []
        for each zx_rm_current in zx_rm_entries
            if zx_get(zx_rm_current, "path", "") is not zx_rm_path then
                set zx_rm_out to push(zx_rm_out, zx_rm_current)
            end
        end
        give back zx_rm_out
    end
    to zx_merge_entry(zx_me_left, zx_me_right, zx_me_mode)
        set zx_me_rank to zx_me_left.rank
        if zx_me_mode is "sum" then
            set zx_me_rank to zx_me_left.rank + zx_me_right.rank
        else
            set zx_me_rank to zx_max_num(zx_me_left.rank, zx_me_right.rank)
        end
        if zx_me_rank > MAX_RANK then
            set zx_me_rank to MAX_RANK
        end
        give back {path: zx_me_left.path, rank: zx_me_rank, last_accessed: zx_max_num(zx_me_left.last_accessed, zx_me_right.last_accessed)}
    end
    to zx_upsert_entry(zx_ue_entries, zx_ue_entry, zx_ue_mode)
        set zx_ue_out to []
        set zx_ue_found to no
        for each zx_ue_current in zx_ue_entries
            if zx_get(zx_ue_current, "path", "") is zx_ue_entry.path then
                set zx_ue_out to push(zx_ue_out, zx_merge_entry(zx_ue_current, zx_ue_entry, zx_ue_mode))
                set zx_ue_found to yes
            else
                set zx_ue_out to push(zx_ue_out, zx_ue_current)
            end
        end
        if zx_ue_found is no then
            set zx_ue_out to push(zx_ue_out, zx_ue_entry)
        end
        give back zx_ue_out
    end
    to zx_normalize_db(zx_nd_value, zx_nd_fallback_now)
        set zx_nd_raw to []
        if is_record(zx_nd_value) then
            set zx_nd_raw to zx_list_or(zx_get(zx_nd_value, "entries", []))
        else if is_list(zx_nd_value) then
            set zx_nd_raw to zx_nd_value
        end
        // Hash-map accumulation keeps normalization O(n) before the final
        // O(n log n) path sort instead of quadratic repeated upserts.
        set zx_nd_map to collections.defaultdict(nothing)
        for each zx_nd_item in zx_nd_raw
            set zx_nd_entry to zx_normalize_entry(zx_nd_item)
            if zx_nd_entry is not nothing then
                set zx_nd_existing to collections.get(zx_nd_map, zx_nd_entry.path).value
                if zx_nd_existing is nothing then
                    set zx_nd_map to collections.put(zx_nd_map, zx_nd_entry.path, zx_nd_entry)
                else
                    set zx_nd_merged to zx_merge_entry(zx_nd_existing, zx_nd_entry, "sum")
                    set zx_nd_map to collections.put(zx_nd_map, zx_nd_entry.path, zx_nd_merged)
                end
            end
        end
        set zx_nd_entries to []
        for each zx_nd_pair in zx_nd_map.entries
            set zx_nd_entries to push(zx_nd_entries, zx_nd_pair[1])
        end
        set zx_nd_entries to sort(zx_nd_entries, "path")
        if length(zx_nd_entries) > MAX_ENTRIES then
            set zx_nd_trimmed to []
            set zx_nd_i to 0
            while zx_nd_i < MAX_ENTRIES
                set zx_nd_trimmed to push(zx_nd_trimmed, zx_nd_entries[zx_nd_i])
                set zx_nd_i to zx_nd_i + 1
            end
            set zx_nd_entries to zx_nd_trimmed
        end
        set zx_nd_updated to zx_non_negative(zx_nd_fallback_now)
        for each zx_nd_entry in zx_nd_entries
            if zx_nd_entry.last_accessed > zx_nd_updated then
                set zx_nd_updated to zx_nd_entry.last_accessed
            end
        end
        set zx_nd_generation to 0
        if is_record(zx_nd_value) then
            set zx_nd_generation_candidate to zx_int_in_range(zx_get(zx_nd_value, "generation", 0), 0, MAX_SAFE_INTEGER)
            if zx_nd_generation_candidate is not nothing then
                set zx_nd_generation to zx_nd_generation_candidate
            end
        end
        give back {format: DB_FORMAT, version: DB_VERSION, updated: zx_nd_updated, entries: zx_nd_entries, generation: zx_nd_generation}
    end
    to zx_empty_db(zx_ed_now)
        give back {format: DB_FORMAT, version: DB_VERSION, updated: zx_non_negative(zx_ed_now), entries: []}
    end

    // ---- Frecency scoring, matching and ranking --------------------------
    to zx_frecency(zx_fr_entry, zx_fr_now)
        if not is_record(zx_fr_entry) then
            give back 0
        end
        set zx_fr_rank to zx_non_negative(zx_get(zx_fr_entry, "rank", 0))
        if zx_fr_rank > MAX_RANK then
            set zx_fr_rank to MAX_RANK
        end
        if zx_fr_rank is 0 then
            give back 0
        end
        set zx_fr_last to zx_non_negative(zx_get(zx_fr_entry, "last_accessed", 0))
        set zx_fr_age to zx_non_negative(zx_fr_now) - zx_fr_last
        if zx_fr_age < 0 then
            set zx_fr_age to 0
        end
        if zx_fr_age < HOUR_SECONDS then
            give back zx_fr_rank
        end
        give back zx_fr_rank / (zx_fr_age / HOUR_SECONDS)
    end
    to zx_text_less(zx_tl_left, zx_tl_right)
        set zx_tl_lbytes to []
        set zx_tl_rbytes to []
        try
            set zx_tl_lbytes to bytes.from_text(zx_text_or(zx_tl_left, ""))
            set zx_tl_rbytes to bytes.from_text(zx_text_or(zx_tl_right, ""))
        catch zx_tl_problem
            give back no
        end
        set zx_tl_i to 0
        while zx_tl_i < length(zx_tl_lbytes) and zx_tl_i < length(zx_tl_rbytes)
            set zx_tl_lb to zx_int_in_range(zx_tl_lbytes[zx_tl_i], 0, 255)
            set zx_tl_rb to zx_int_in_range(zx_tl_rbytes[zx_tl_i], 0, 255)
            if zx_tl_lb is nothing or zx_tl_rb is nothing then
                give back no
            end
            if zx_tl_lb < zx_tl_rb then
                give back yes
            end
            if zx_tl_lb > zx_tl_rb then
                give back no
            end
            set zx_tl_i to zx_tl_i + 1
        end
        if length(zx_tl_lbytes) < length(zx_tl_rbytes) then
            give back yes
        end
        give back no
    end
    to zx_before_entry(zx_be_left, zx_be_right, zx_be_now)
        set zx_be_lscore to zx_frecency(zx_be_left, zx_be_now)
        set zx_be_rscore to zx_frecency(zx_be_right, zx_be_now)
        if zx_be_lscore > zx_be_rscore then
            give back yes
        end
        if zx_be_lscore < zx_be_rscore then
            give back no
        end
        set zx_be_llast to zx_get(zx_record_or(zx_be_left), "last_accessed", 0)
        set zx_be_rlast to zx_get(zx_record_or(zx_be_right), "last_accessed", 0)
        if zx_be_llast is nothing then
            set zx_be_llast to 0
        end
        if zx_be_rlast is nothing then
            set zx_be_rlast to 0
        end
        set zx_be_laccess to zx_non_negative(zx_be_llast)
        set zx_be_raccess to zx_non_negative(zx_be_rlast)
        if zx_be_laccess > zx_be_raccess then
            give back yes
        end
        if zx_be_laccess < zx_be_raccess then
            give back no
        end
        set zx_be_lrank to zx_non_negative(zx_get(zx_record_or(zx_be_left), "rank", 0))
        set zx_be_rrank to zx_non_negative(zx_get(zx_record_or(zx_be_right), "rank", 0))
        if zx_be_lrank > zx_be_rrank then
            give back yes
        end
        if zx_be_lrank < zx_be_rrank then
            give back no
        end
        set zx_be_lpath to zx_text_or(zx_get(zx_record_or(zx_be_left), "path", ""), "")
        set zx_be_rpath to zx_text_or(zx_get(zx_record_or(zx_be_right), "path", ""), "")
        if zx_text_less(zx_be_lpath, zx_be_rpath) is yes then
            give back yes
        end
        give back no
    end
    to zx_merge_sorted_entries(zx_ms_left, zx_ms_right, zx_ms_now)
        set zx_ms_out to []
        set zx_ms_i to 0
        set zx_ms_j to 0
        while zx_ms_i < length(zx_ms_left) and zx_ms_j < length(zx_ms_right)
            if zx_before_entry(zx_ms_right[zx_ms_j], zx_ms_left[zx_ms_i], zx_ms_now) is yes then
                set zx_ms_out to push(zx_ms_out, zx_ms_right[zx_ms_j])
                set zx_ms_j to zx_ms_j + 1
            else
                set zx_ms_out to push(zx_ms_out, zx_ms_left[zx_ms_i])
                set zx_ms_i to zx_ms_i + 1
            end
        end
        while zx_ms_i < length(zx_ms_left)
            set zx_ms_out to push(zx_ms_out, zx_ms_left[zx_ms_i])
            set zx_ms_i to zx_ms_i + 1
        end
        while zx_ms_j < length(zx_ms_right)
            set zx_ms_out to push(zx_ms_out, zx_ms_right[zx_ms_j])
            set zx_ms_j to zx_ms_j + 1
        end
        give back zx_ms_out
    end
    to zx_sort_entries(zx_se_entries, zx_se_now)
        set zx_se_input to []
        if is_list(zx_se_entries) then
            for each zx_se_item in zx_se_entries
                set zx_se_input to push(zx_se_input, zx_se_item)
            end
        end
        set zx_se_base to sort(zx_se_input, "path")
        set zx_se_width to 1
        while zx_se_width < length(zx_se_base)
            set zx_se_next to []
            set zx_se_start to 0
            while zx_se_start < length(zx_se_base)
                set zx_se_mid to zx_se_start + zx_se_width
                if zx_se_mid > length(zx_se_base) then
                    set zx_se_mid to length(zx_se_base)
                end
                set zx_se_end to zx_se_start + zx_se_width * 2
                if zx_se_end > length(zx_se_base) then
                    set zx_se_end to length(zx_se_base)
                end
                set zx_se_i to zx_se_start
                set zx_se_j to zx_se_mid
                while zx_se_i < zx_se_mid and zx_se_j < zx_se_end
                    if zx_before_entry(zx_se_base[zx_se_j], zx_se_base[zx_se_i], zx_se_now) is yes then
                        set zx_se_next to push(zx_se_next, zx_se_base[zx_se_j])
                        set zx_se_j to zx_se_j + 1
                    else
                        set zx_se_next to push(zx_se_next, zx_se_base[zx_se_i])
                        set zx_se_i to zx_se_i + 1
                    end
                end
                while zx_se_i < zx_se_mid
                    set zx_se_next to push(zx_se_next, zx_se_base[zx_se_i])
                    set zx_se_i to zx_se_i + 1
                end
                while zx_se_j < zx_se_end
                    set zx_se_next to push(zx_se_next, zx_se_base[zx_se_j])
                    set zx_se_j to zx_se_j + 1
                end
                set zx_se_start to zx_se_end
            end
            set zx_se_base to zx_se_next
            set zx_se_width to zx_se_width * 2
        end
        give back zx_se_base
    end
    to zx_query_is_invalid(zx_qi_query)
        if is_list(zx_qi_query) then
            if length(zx_qi_query) > MAX_QUERY_BYTES + 1 then
                give back yes
            end
            set zx_qi_total to 0
            set zx_qi_count to 0
            for each zx_qi_item in zx_qi_query
                if not is_text(zx_qi_item) then
                    give back yes
                end
                if zx_qi_count > 0 then
                    set zx_qi_total to zx_qi_total + 1
                end
                set zx_qi_total to zx_qi_total + zx_byte_length(zx_qi_item)
                set zx_qi_count to zx_qi_count + 1
                if zx_qi_total > MAX_QUERY_BYTES or zx_text_has_control(zx_qi_item) then
                    give back yes
                end
            end
            give back no
        end
        if not is_text(zx_qi_query) then
            give back yes
        end
        if zx_byte_length(zx_qi_query) > MAX_QUERY_BYTES or zx_text_has_control(zx_qi_query) then
            give back yes
        end
        give back no
    end
    to zx_query_words(zx_qw_query)
        set zx_qw_text to ""
        if is_list(zx_qw_query) then
            if length(zx_qw_query) > MAX_QUERY_BYTES + 1 then
                give back []
            end
            set zx_qw_used to 0
            set zx_qw_count to 0
            for each zx_qw_item in zx_qw_query
                if not is_text(zx_qw_item) then
                    give back []
                end
                set zx_qw_item_len to zx_byte_length(zx_qw_item)
                if zx_qw_count > 0 then
                    set zx_qw_used to zx_qw_used + 1
                end
                set zx_qw_used to zx_qw_used + zx_qw_item_len
                if zx_qw_used > MAX_QUERY_BYTES then
                    give back []
                end
                if zx_qw_text is "" then
                    set zx_qw_text to zx_qw_item
                else
                    set zx_qw_text to zx_qw_text + " " + zx_qw_item
                end
                set zx_qw_count to zx_qw_count + 1
            end
        else
            set zx_qw_text to zx_text_or(zx_qw_query, "")
        end
        if zx_byte_length(zx_qw_text) > MAX_QUERY_BYTES then
            give back []
        end
        if zx_text_has_control(zx_qw_text) then
            give back []
        end
        set zx_qw_text to text.trim(zx_qw_text)
        if zx_qw_text is "" then
            give back []
        end
        set zx_qw_out to []
        for each zx_qw_part in text.split(zx_qw_text, " ")
            set zx_qw_word to text.trim(zx_qw_part)
            if zx_qw_word is not "" then
                set zx_qw_out to push(zx_qw_out, zx_qw_word)
            end
        end
        give back zx_qw_out
    end
    to zx_query_term_is_regex(zx_qtir_term)
        if not is_text(zx_qtir_term) then
            give back no
        end
        if text.contains(zx_qtir_term, BACKSLASH_TEXT) then
            give back yes
        end
        for each zx_qtir_meta in ["^", "$", ".", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|"]
            if text.contains(zx_qtir_term, zx_qtir_meta) then
                give back yes
            end
        end
        give back no
    end
    to zx_matches_path_budget(zx_mpb_path, zx_mpb_words, zx_mpb_budget)
        set zx_mpb_b to zx_mpb_budget
        if not is_text(zx_mpb_path) or not is_list(zx_mpb_words) then
            give back {match: no, budget: zx_mpb_b}
        end
        set zx_mpb_hay to text.lowercase(zx_mpb_path)
        set zx_mpb_ok to yes
        for each zx_mpb_word in zx_mpb_words
            if zx_get(zx_mpb_b, "exhausted", no) is yes then
                set zx_mpb_ok to no
                break
            end
            if not is_text(zx_mpb_word) then
                set zx_mpb_ok to no
                break
            end
            set zx_mpb_breq to zx_budget_bytes_copy(zx_mpb_b, zx_byte_length(zx_mpb_path) + zx_byte_length(zx_mpb_word) + 64)
            set zx_mpb_b to zx_mpb_breq.budget
            if zx_mpb_breq.ok is no then
                set zx_mpb_ok to no
                break
            end
            set zx_mpb_sreq to zx_budget_step_copy(zx_mpb_b)
            set zx_mpb_b to zx_mpb_sreq.budget
            if zx_mpb_sreq.ok is no then
                set zx_mpb_ok to no
                break
            end
            if zx_query_term_is_regex(zx_mpb_word) is yes then
                set zx_mpb_rres to zx_regex_match_budget_ci(zx_mpb_path, zx_mpb_word, zx_mpb_b, yes)
                set zx_mpb_b to zx_mpb_rres.budget
                if zx_mpb_rres.ok is no or zx_get(zx_mpb_b, "exhausted", no) is yes or zx_mpb_rres.match is no then
                    set zx_mpb_ok to no
                    break
                end
            else
                if text.contains(zx_mpb_hay, text.lowercase(zx_mpb_word)) is no then
                    set zx_mpb_ok to no
                    break
                end
            end
        end
        if zx_get(zx_mpb_b, "exhausted", no) is yes then
            set zx_mpb_ok to no
        end
        give back {match: zx_mpb_ok, budget: zx_mpb_b}
    end
    to zx_matches_path(zx_mp_path, zx_mp_words)
        set zx_mp_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_mp_result to zx_matches_path_budget(zx_mp_path, zx_mp_words, zx_mp_budget)
        give back zx_mp_result.match
    end
    to zx_query_entries(zx_qe_db, zx_qe_query, zx_qe_now, zx_qe_options)
        set zx_qe_opts to zx_record_or(zx_qe_options)
        if not is_record(zx_qe_db) then
            give back []
        end
        set zx_qe_raw_entries to zx_get(zx_qe_db, "entries", nothing)
        if not is_list(zx_qe_raw_entries) then
            give back []
        end
        set zx_qe_now_i to zx_int_in_range(zx_get(zx_qe_opts, "now", zx_qe_now), 0, MAX_SAFE_INTEGER)
        if zx_qe_now_i is nothing then
            set zx_qe_now_i to zx_int_in_range(zx_qe_now, 0, MAX_SAFE_INTEGER)
        end
        if zx_qe_now_i is nothing then
            give back []
        end
        set zx_qe_patterns to zx_list_or(zx_get(zx_qe_opts, "exclusions", []))
        set zx_qe_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_qe_prep_res to zx_prepare_exclusions_budget(zx_qe_patterns, zx_qe_budget)
        set zx_qe_budget to zx_qe_prep_res.budget
        set zx_qe_prepared to zx_qe_prep_res.prepared
        set zx_qe_raw_count to length(zx_qe_raw_entries)
        if zx_qe_raw_count > MAX_ENTRIES then
            set zx_qe_raw_count to MAX_ENTRIES
        end
        if length(zx_qe_prepared) > 0 and zx_qe_raw_count * length(zx_qe_prepared) > MAX_EXCLUSION_PAIRS then
            give back []
        end
        set zx_qe_include to zx_get(zx_qe_opts, "include_excluded", no)
        if zx_query_is_invalid(zx_qe_query) is yes then
            give back []
        end
        set zx_qe_words to zx_query_words(zx_qe_query)
        set zx_qe_entries to []
        set zx_qe_count to 0
        for each zx_qe_raw in zx_qe_raw_entries
            if zx_qe_count >= MAX_ENTRIES or zx_get(zx_qe_budget, "exhausted", no) is yes then
                break
            end
            set zx_qe_entry to zx_normalize_entry(zx_qe_raw)
            if zx_qe_entry is not nothing then
                set zx_qe_count to zx_qe_count + 1
                set zx_qe_ok to yes
                if zx_qe_include is no then
                    set zx_qe_ex_res to zx_excluded_prepared_budget(zx_qe_entry.path, zx_qe_prepared, zx_qe_budget)
                    set zx_qe_budget to zx_qe_ex_res.budget
                    if zx_qe_ex_res.excluded is yes then
                        set zx_qe_ok to no
                    end
                end
                if zx_get(zx_qe_budget, "exhausted", no) is yes then
                    give back []
                end
                if zx_qe_ok is yes then
                    set zx_qe_match_res to zx_matches_path_budget(zx_qe_entry.path, zx_qe_words, zx_qe_budget)
                    set zx_qe_budget to zx_qe_match_res.budget
                    if zx_get(zx_qe_budget, "exhausted", no) is yes then
                        give back []
                    end
                    if zx_qe_match_res.match is yes then
                        set zx_qe_entries to push(zx_qe_entries, zx_qe_entry)
                    end
                end
            end
        end
        if zx_get(zx_qe_budget, "exhausted", no) is yes then
            give back []
        end
        set zx_qe_sorted to zx_sort_entries(zx_qe_entries, zx_qe_now_i)
        set zx_qe_out to []
        for each zx_qe_ranked in zx_qe_sorted
            set zx_qe_out to push(zx_qe_out, {path: zx_qe_ranked.path, rank: zx_qe_ranked.rank, last_accessed: zx_qe_ranked.last_accessed, score: zx_frecency(zx_qe_ranked, zx_qe_now_i)})
        end
        set zx_qe_limit to zx_int_or(zx_get(zx_qe_opts, "limit", 0), 0)
        if zx_qe_limit > 0 and length(zx_qe_out) > zx_qe_limit then
            set zx_qe_limited to []
            set zx_qe_i to 0
            while zx_qe_i < zx_qe_limit
                set zx_qe_limited to push(zx_qe_limited, zx_qe_out[zx_qe_i])
                set zx_qe_i to zx_qe_i + 1
            end
            set zx_qe_out to zx_qe_limited
        end
        give back zx_qe_out
    end
    to zx_resolve_query(zx_rq_db, zx_rq_query, zx_rq_now, zx_rq_options)
        set zx_rq_matches to zx_query_entries(zx_rq_db, zx_rq_query, zx_rq_now, zx_rq_options)
        if length(zx_rq_matches) is 0 then
            give back nothing
        end
        give back zx_rq_matches[0].path
    end

    // ---- Database parsing, formatting, loading, saving -------------------
    to zx_payload_to_db(zx_pd_payload, zx_pd_now)
        if is_record(zx_pd_payload) then
            if zx_get(zx_pd_payload, "format", "") is not "" then
                if zx_get(zx_pd_payload, "format", "") is not DB_FORMAT then
                    give back nothing
                end
            end
            give back zx_normalize_db(zx_pd_payload, zx_pd_now)
        end
        if is_list(zx_pd_payload) then
            give back zx_normalize_db(zx_pd_payload, zx_pd_now)
        end
        give back nothing
    end
    to zx_legacy_escape_path(zx_le_path)
        set zx_le_out to ""
        set zx_le_i to 0
        while zx_le_i < length(zx_le_path)
            set zx_le_ch to zx_char_at(zx_le_path, zx_le_i)
            if zx_le_ch is BACKSLASH_TEXT then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + BACKSLASH_TEXT
            else if zx_le_ch is NEWLINE_TEXT then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + "n"
            else if zx_le_ch is CR_TEXT then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + "r"
            else if zx_le_ch is LEGACY_SEPARATOR then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + LEGACY_SEPARATOR
            else if zx_le_i is 0 and zx_le_ch is "#" then
                set zx_le_out to zx_le_out + BACKSLASH_TEXT + "#"
            else
                set zx_le_out to zx_le_out + zx_le_ch
            end
            set zx_le_i to zx_le_i + 1
        end
        give back zx_le_out
    end
    to zx_legacy_parse_line(zx_lp_line)
        set zx_lp_fields to []
        set zx_lp_cur to ""
        set zx_lp_escaped to no
        set zx_lp_ok to yes
        set zx_lp_i to 0
        while zx_lp_i < length(zx_lp_line)
            set zx_lp_ch to zx_char_at(zx_lp_line, zx_lp_i)
            if zx_lp_escaped is yes then
                if zx_lp_ch is BACKSLASH_TEXT then
                    set zx_lp_cur to zx_lp_cur + BACKSLASH_TEXT
                else if zx_lp_ch is "n" then
                    set zx_lp_cur to zx_lp_cur + NEWLINE_TEXT
                else if zx_lp_ch is "r" then
                    set zx_lp_cur to zx_lp_cur + CR_TEXT
                else if zx_lp_ch is LEGACY_SEPARATOR then
                    set zx_lp_cur to zx_lp_cur + LEGACY_SEPARATOR
                else if zx_lp_ch is "#" then
                    set zx_lp_cur to zx_lp_cur + "#"
                else
                    set zx_lp_ok to no
                end
                set zx_lp_escaped to no
            else if zx_lp_ch is BACKSLASH_TEXT then
                set zx_lp_escaped to yes
            else if zx_lp_ch is LEGACY_SEPARATOR then
                set zx_lp_fields to push(zx_lp_fields, zx_lp_cur)
                set zx_lp_cur to ""
            else
                set zx_lp_cur to zx_lp_cur + zx_lp_ch
            end
            if zx_lp_ok is no then
                break
            end
            set zx_lp_i to zx_lp_i + 1
        end
        if zx_lp_ok is yes and zx_lp_escaped is yes then
            set zx_lp_ok to no
        end
        if zx_lp_ok is yes then
            set zx_lp_fields to push(zx_lp_fields, zx_lp_cur)
        end
        give back {ok: zx_lp_ok, fields: zx_lp_fields}
    end
    to zx_parse_legacy_db(zx_pl_text, zx_pl_now)
        if not is_text(zx_pl_text) then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database is not text"}
        end
        if zx_byte_length(zx_pl_text) > MAX_DB_BYTES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database is too large"}
        end
        // Count line breaks before splitting so a newline flood cannot force
        // millions of temporary strings to be allocated.
        if text.count(zx_pl_text, NEWLINE_TEXT) + 1 > MAX_LEGACY_LINES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database has too many lines"}
        end
        set zx_pl_lines to zx_split_lines(zx_pl_text)
        if length(zx_pl_lines) > MAX_LEGACY_LINES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database has too many lines"}
        end
        set zx_pl_entries to []
        set zx_pl_invalid to 0
        for each zx_pl_raw in zx_pl_lines
            set zx_pl_line to zx_pl_raw
            if text.ends_with(zx_pl_line, CR_TEXT) then
                set zx_pl_line to text.slice(zx_pl_line, 0, length(zx_pl_line) - 1)
            end
            if zx_byte_length(zx_pl_line) > MAX_LEGACY_LINE_BYTES then
                set zx_pl_invalid to zx_pl_invalid + 1
            else if zx_pl_line is "" or text.trim(zx_pl_line) is "" then
                // Ignore blank lines without trimming stored paths.
            else if text.starts_with(zx_pl_line, "#") then
                // Legacy comments are ignored only when unescaped at column 0.
            else
                set zx_pl_parsed to zx_legacy_parse_line(zx_pl_line)
                set zx_pl_valid to no
                if zx_pl_parsed.ok is yes and length(zx_pl_parsed.fields) is 3 then
                    set zx_pl_path to zx_pl_parsed.fields[0]
                    set zx_pl_rank_n to zx_int_in_range(zx_pl_parsed.fields[1], 0, MAX_RANK)
                    set zx_pl_last_n to zx_int_in_range(zx_pl_parsed.fields[2], 0, MAX_SAFE_INTEGER)
                    if zx_pl_path is not "" and text.contains(zx_pl_path, NUL_BYTE) is no and zx_pl_rank_n is not nothing and zx_pl_last_n is not nothing then
                        set zx_pl_entry to zx_normalize_entry({path: zx_pl_path, rank: zx_pl_rank_n, last_accessed: zx_pl_last_n})
                        if zx_pl_entry is not nothing then
                            set zx_pl_entries to push(zx_pl_entries, zx_pl_entry)
                            set zx_pl_valid to yes
                        end
                    end
                end
                if zx_pl_valid is no then
                    set zx_pl_invalid to zx_pl_invalid + 1
                end
            end
        end
        if zx_pl_invalid > 0 then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: zx_pl_invalid, message: "legacy database contains invalid lines"}
        end
        if length(zx_pl_entries) > MAX_ENTRIES then
            give back {ok: no, corrupt: yes, legacy: yes, db: nothing, invalid_lines: 0, message: "legacy database has too many entries"}
        end
        give back {ok: yes, corrupt: no, legacy: yes, db: zx_normalize_db(zx_pl_entries, zx_pl_now), invalid_lines: 0, message: ""}
    end
    to zx_parse_database_at_key(zx_pdb_text, zx_pdb_now, zx_pdb_key_path)
        if not is_text(zx_pdb_text) then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is not text"}
        end
        if zx_byte_length(zx_pdb_text) > MAX_DB_BYTES then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is too large"}
        end
        set zx_pdb_clean to text.trim(zx_pdb_text)
        if zx_pdb_clean is "" then
            // An existing empty/whitespace-only file is a truncated or
            // overwritten database, never a valid empty database. Only a
            // genuinely missing file initializes empty state.
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database is empty or incomplete"}
        end
        // Inspect only the first line; do not split the whole payload before
        // format detection (prevents duplicate allocation on newline floods).
        set zx_pdb_nl to text.index_of(zx_pdb_text, "\n")
        set zx_pdb_first to zx_pdb_text
        if zx_pdb_nl is not nothing then
            set zx_pdb_first to text.slice(zx_pdb_text, 0, zx_pdb_nl)
        end
        set zx_pdb_header to text.trim(zx_pdb_first)
        if text.starts_with(zx_pdb_header, DB_FORMAT) then
            if length(zx_pdb_header) is not length(DB_FORMAT) + 1 + length(to_text(DB_VERSION)) + 1 + 64 then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            if zx_pdb_nl is nothing then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database body is missing"}
            end
            set zx_pdb_body to text.trim(text.slice(zx_pdb_text, zx_pdb_nl + 1, length(zx_pdb_text) - zx_pdb_nl - 1))
            set zx_pdb_rest to text.slice(zx_pdb_header, length(DB_FORMAT) + 1, length(zx_pdb_header) - length(DB_FORMAT) - 1)
            set zx_pdb_gap to text.index_of(zx_pdb_rest, " ")
            if zx_pdb_gap is nothing or zx_pdb_gap <= 0 then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            set zx_pdb_version to text.slice(zx_pdb_rest, 0, zx_pdb_gap)
            set zx_pdb_checksum to text.slice(zx_pdb_rest, zx_pdb_gap + 1, length(zx_pdb_rest) - zx_pdb_gap - 1)
            if text.contains(zx_pdb_checksum, " ") or text.contains(zx_pdb_version, " ") then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            set zx_pdb_hex_ok to yes
            set zx_pdb_hi to 0
            while zx_pdb_hi < length(zx_pdb_checksum)
                if text.contains("0123456789abcdef", zx_char_at(zx_pdb_checksum, zx_pdb_hi)) is no then
                    set zx_pdb_hex_ok to no
                    break
                end
                set zx_pdb_hi to zx_pdb_hi + 1
            end
            if zx_pdb_hex_ok is no or length(zx_pdb_checksum) is not 64 then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database header is malformed"}
            end
            if zx_pdb_version is not to_text(DB_VERSION) then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "unsupported database version: " + zx_pdb_version}
            end
            // Authenticate only with the existing key. Missing or transiently
            // unreadable key state is a key error, never database corruption.
            set zx_pdb_key_status to zx_integrity_key_status_at(zx_pdb_key_path)
            if zx_pdb_key_status.ok is no then
                give back {ok: no, corrupt: no, key_error: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database authentication key unavailable: " + zx_pdb_key_status.message}
            end
            set zx_pdb_expected to zx_db_checksum_with_key(zx_pdb_body, zx_pdb_key_status.key)
            if zx_pdb_expected is "" then
                give back {ok: no, corrupt: no, key_error: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database authentication key failed"}
            end
            if zx_constant_time_equal(zx_pdb_expected, zx_pdb_checksum) is no then
                // Never trust or expose payload bytes from a checksum mismatch.
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database authentication failed"}
            end
            set zx_pdb_payload to nothing
            try
                set zx_pdb_payload to json.parse(zx_pdb_body)
            catch error
                set zx_pdb_payload to nothing
            end
            set zx_pdb_db to nothing
            if zx_pdb_payload is not nothing then
                set zx_pdb_db to zx_payload_to_db(zx_pdb_payload, zx_pdb_now)
            end
            if zx_pdb_db is nothing then
                give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "database payload is invalid"}
            end
            give back {ok: yes, corrupt: no, legacy: no, db: zx_pdb_db, invalid_lines: 0, checksum: zx_pdb_checksum, message: ""}
        end
        if text.starts_with(zx_pdb_clean, "{") or text.starts_with(zx_pdb_clean, "[") then
            give back {ok: no, corrupt: yes, legacy: no, db: nothing, invalid_lines: 0, message: "unchecksummed JSON database rejected"}
        end
        give back zx_parse_legacy_db(zx_pdb_text, zx_pdb_now)
    end
    to zx_parse_database(zx_pdb_text, zx_pdb_now)
        give back zx_parse_database_at_key(zx_pdb_text, zx_pdb_now, zx_integrity_key_path())
    end
    to zx_format_database_with_key(zx_fwk_db, zx_fwk_key)
        set zx_fwk_norm to zx_normalize_db(zx_fwk_db, 0)
        set zx_fwk_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_fwk_norm.updated, generation: zx_fwk_norm.generation, entries: zx_fwk_norm.entries})
        set zx_fwk_checksum to zx_db_checksum_with_key(zx_fwk_body, zx_fwk_key)
        give back DB_FORMAT + " " + to_text(DB_VERSION) + " " + zx_fwk_checksum + "\n" + zx_fwk_body + "\n"
    end
    to zx_format_database(zx_fd_db)
        set zx_fd_norm to zx_normalize_db(zx_fd_db, 0)
        set zx_fd_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_fd_norm.updated, generation: zx_fd_norm.generation, entries: zx_fd_norm.entries})
        set zx_fd_checksum to zx_db_checksum(zx_fd_body)
        give back DB_FORMAT + " " + to_text(DB_VERSION) + " " + zx_fd_checksum + "\n" + zx_fd_body + "\n"
    end
    to zx_format_legacy_database(zx_fl_db)
        set zx_fl_norm to zx_normalize_db(zx_fl_db, 0)
        set zx_fl_lines to []
        for each zx_fl_entry in zx_fl_norm.entries
            set zx_fl_lines to push(zx_fl_lines, zx_legacy_escape_path(zx_fl_entry.path) + LEGACY_SEPARATOR + to_text(zx_fl_entry.rank) + LEGACY_SEPARATOR + to_text(zx_fl_entry.last_accessed))
        end
        give back text.join(zx_fl_lines, "\n")
    end
    to zx_rollback_head_path(zx_rhp_db_path)
        give back zx_rhp_db_path + ".rollback.tmp"
    end
    to zx_rollback_head_encode(zx_rhe_path, zx_rhe_generation, zx_rhe_checksum, zx_rhe_key)
        if not is_text(zx_rhe_path) or zx_rhe_path is "" or not is_text(zx_rhe_checksum) then
            give back ""
        end
        set zx_rhe_gen to zx_int_in_range(zx_rhe_generation, 0, MAX_SAFE_INTEGER)
        if zx_rhe_gen is nothing then
            give back ""
        end
        set zx_rhe_body to json.stringify({format: "app-zoxide-rollback", version: 1, path: zx_rhe_path, generation: zx_rhe_gen, checksum: zx_rhe_checksum})
        set zx_rhe_mac to zx_hmac_sha256(zx_rhe_key, "app-zoxide-rollback:v1:" + zx_rhe_body)
        if zx_rhe_mac is "" then
            give back ""
        end
        give back "app-zoxide-rollback 1 " + zx_rhe_mac + "\n" + zx_rhe_body + "\n"
    end
    to zx_rollback_head_read(zx_rhr_db_path)
        set zx_rhr_result to {ok: yes, present: no, generation: 0, checksum: "", message: ""}
        set zx_rhr_head to zx_rollback_head_path(zx_rhr_db_path)
        set zx_rhr_read to zx_read_bounded_regular_file(zx_rhr_head, 4096)
        if zx_get(zx_rhr_read, "missing", no) is yes then
            give back zx_rhr_result
        end
        if zx_rhr_read.ok is no then
            set zx_rhr_result.ok to no
            set zx_rhr_result.present to yes
            set zx_rhr_result.message to "rollback protection metadata is unreadable"
            give back zx_rhr_result
        end
        set zx_rhr_result.present to yes
        set zx_rhr_text to zx_rhr_read.text
        set zx_rhr_nl to text.index_of(zx_rhr_text, "\n")
        if zx_rhr_nl is nothing then
            set zx_rhr_result.ok to no
            set zx_rhr_result.message to "rollback protection metadata is malformed"
            give back zx_rhr_result
        end
        set zx_rhr_header to text.trim(text.slice(zx_rhr_text, 0, zx_rhr_nl))
        set zx_rhr_body to text.trim(text.slice(zx_rhr_text, zx_rhr_nl + 1, length(zx_rhr_text) - zx_rhr_nl - 1))
        set zx_rhr_prefix to "app-zoxide-rollback 1 "
        if text.starts_with(zx_rhr_header, zx_rhr_prefix) is no or length(zx_rhr_header) is not length(zx_rhr_prefix) + 64 then
            set zx_rhr_result.ok to no
            set zx_rhr_result.message to "rollback protection metadata is malformed"
            give back zx_rhr_result
        end
        set zx_rhr_mac to text.slice(zx_rhr_header, length(zx_rhr_prefix), 64)
        set zx_rhr_key_status to zx_integrity_key_status_at(zx_integrity_key_path())
        if zx_rhr_key_status.ok is no then
            set zx_rhr_result.ok to no
            set zx_rhr_result.message to "rollback protection key unavailable"
            give back zx_rhr_result
        end
        set zx_rhr_expected to zx_hmac_sha256(zx_rhr_key_status.key, "app-zoxide-rollback:v1:" + zx_rhr_body)
        if zx_constant_time_equal(zx_rhr_expected, zx_rhr_mac) is no then
            set zx_rhr_result.ok to no
            set zx_rhr_result.message to "rollback protection metadata authentication failed"
            give back zx_rhr_result
        end
        set zx_rhr_payload to nothing
        try
            set zx_rhr_payload to json.parse(zx_rhr_body)
        catch zx_rhr_parse_problem
            set zx_rhr_payload to nothing
        end
        if not is_record(zx_rhr_payload) or zx_get(zx_rhr_payload, "format", "") is not "app-zoxide-rollback" or zx_get(zx_rhr_payload, "version", 0) is not 1 or zx_get(zx_rhr_payload, "path", "") is not zx_rhr_db_path then
            set zx_rhr_result.ok to no
            set zx_rhr_result.message to "rollback protection metadata is malformed"
            give back zx_rhr_result
        end
        set zx_rhr_gen to zx_int_in_range(zx_get(zx_rhr_payload, "generation", nothing), 0, MAX_SAFE_INTEGER)
        set zx_rhr_sum to zx_get(zx_rhr_payload, "checksum", "")
        if zx_rhr_gen is nothing or not is_text(zx_rhr_sum) or length(zx_rhr_sum) is not 64 then
            set zx_rhr_result.ok to no
            set zx_rhr_result.message to "rollback protection metadata is malformed"
            give back zx_rhr_result
        end
        set zx_rhr_result.generation to zx_rhr_gen
        set zx_rhr_result.checksum to zx_rhr_sum
        give back zx_rhr_result
    end
    to zx_rollback_head_write(zx_rhw_db_path, zx_rhw_generation, zx_rhw_checksum, zx_rhw_token)
        set zx_rhw_key to zx_integrity_key()
        if zx_rhw_key is "" then
            give back {ok: no, message: "integrity key is unavailable"}
        end
        set zx_rhw_text to zx_rollback_head_encode(zx_rhw_db_path, zx_rhw_generation, zx_rhw_checksum, zx_rhw_key)
        if zx_rhw_text is "" then
            give back {ok: no, message: "cannot encode rollback protection metadata"}
        end
        set zx_rhw_write to zx_write_text_atomic(zx_rollback_head_path(zx_rhw_db_path), zx_rhw_text, zx_rhw_token)
        if zx_rhw_write.ok is no then
            give back {ok: no, message: "cannot write rollback protection metadata: " + zx_rhw_write.message}
        end
        give back {ok: yes, message: ""}
    end
    to zx_rollback_check_loaded(zx_rcl_path, zx_rcl_parsed)
        if zx_get(zx_rcl_parsed, "ok", no) is not yes then
            give back zx_rcl_parsed
        end
        set zx_rcl_head to zx_rollback_head_read(zx_rcl_path)
        if zx_get(zx_rcl_parsed, "legacy", no) is yes then
            if zx_rcl_head.present is yes then
                set zx_rcl_parsed.ok to no
                set zx_rcl_parsed.corrupt to no
                set zx_rcl_parsed.legacy_downgrade to yes
                set zx_rcl_parsed.rollback to yes
                set zx_rcl_parsed.db to nothing
                set zx_rcl_parsed.message to "legacy database rejected: a previously authenticated database existed"
            end
            give back zx_rcl_parsed
        end
        if zx_rcl_head.ok is no then
            set zx_rcl_parsed.ok to no
            set zx_rcl_parsed.corrupt to yes
            set zx_rcl_parsed.db to nothing
            set zx_rcl_parsed.message to zx_rcl_head.message
            give back zx_rcl_parsed
        end
        if zx_rcl_head.present is no then
            give back zx_rcl_parsed
        end
        set zx_rcl_db_gen to zx_int_in_range(zx_get(zx_get(zx_rcl_parsed, "db", {}), "generation", 0), 0, MAX_SAFE_INTEGER)
        if zx_rcl_db_gen is nothing then
            set zx_rcl_db_gen to 0
        end
        set zx_rcl_sum to zx_text_or(zx_get(zx_rcl_parsed, "checksum", ""), "")
        if zx_rcl_db_gen < zx_rcl_head.generation then
            set zx_rcl_parsed.ok to no
            set zx_rcl_parsed.corrupt to no
            set zx_rcl_parsed.rollback to yes
            set zx_rcl_parsed.db to nothing
            set zx_rcl_parsed.message to "database rollback or replay detected"
            give back zx_rcl_parsed
        end
        if zx_rcl_db_gen is zx_rcl_head.generation and zx_rcl_head.checksum is not "" and zx_rcl_sum is not zx_rcl_head.checksum then
            set zx_rcl_parsed.ok to no
            set zx_rcl_parsed.corrupt to no
            set zx_rcl_parsed.rollback to yes
            set zx_rcl_parsed.db to nothing
            set zx_rcl_parsed.message to "database replay detected: generation/content mismatch"
            give back zx_rcl_parsed
        end
        give back zx_rcl_parsed
    end
    to zx_load_database(zx_ld_path)
        if not is_text(zx_ld_path) or zx_ld_path is "" then
            give back {ok: no, missing: no, corrupt: no, invalid_path: yes, legacy: no, db: nothing, path: "", raw: "", message: "database path must be text"}
        end
        if zx_app_state_target_allowed(zx_ld_path) is no then
            give back {ok: no, missing: no, corrupt: no, invalid_path: yes, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database path is not an allowed app state file"}
        end
        set zx_ld_meta to zx_lstat_basic(zx_ld_path)
        if zx_ld_meta is not nothing and zx_stat_private_for_path(zx_ld_path, zx_ld_meta) is no then
            give back {ok: no, missing: no, corrupt: no, invalid_path: yes, legacy: no, db: nothing, path: zx_ld_path, raw: "", message: "database file permissions are not private"}
        end
        set zx_ld_read to zx_read_bounded_regular_file(zx_ld_path, MAX_DB_BYTES)
        set zx_ld_path_used to zx_get(zx_ld_read, "path", zx_ld_path)
        if zx_get(zx_ld_read, "missing", no) is yes then
            give back {ok: no, missing: yes, corrupt: no, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path_used, raw: "", message: "database not found"}
        end
        if zx_ld_read.ok is no then
            set zx_ld_is_invalid to no
            if zx_get(zx_ld_read, "invalid_path", no) is yes then
                set zx_ld_is_invalid to yes
            end
            set zx_ld_msg to zx_text_or(zx_get(zx_ld_read, "message", ""), "cannot read database")
            if text.contains(zx_ld_msg, "cannot be a symlink") or text.contains(zx_ld_msg, "not a regular") or text.contains(zx_ld_msg, "device or virtual") or text.contains(zx_ld_msg, "symlink components") or text.contains(zx_ld_msg, "path is too long") or text.contains(zx_ld_msg, "control characters") then
                set zx_ld_is_invalid to yes
            end
            give back {ok: no, missing: no, corrupt: zx_ld_is_invalid is no, invalid_path: zx_ld_is_invalid, legacy: no, db: nothing, path: zx_ld_path_used, raw: "", message: zx_ld_msg}
        end
        set zx_ld_text to zx_ld_read.text
        if zx_byte_length(zx_ld_text) > MAX_DB_BYTES then
            give back {ok: no, missing: no, corrupt: yes, invalid_path: no, legacy: no, db: nothing, path: zx_ld_path_used, raw: "", message: "database is too large"}
        end
        set zx_ld_parsed to zx_parse_database(zx_ld_text, 0)
        set zx_ld_parsed.path to zx_ld_path_used
        set zx_ld_parsed.raw to zx_ld_text
        set zx_ld_parsed.missing to no
        set zx_ld_parsed.invalid_path to no
        set zx_ld_parsed to zx_rollback_check_loaded(zx_ld_path_used, zx_ld_parsed)
        // Heal a crash window where the signed database advanced but its
        // rollback floor was not yet persisted.
        if zx_get(zx_ld_parsed, "ok", no) is yes and zx_get(zx_ld_parsed, "legacy", no) is no and zx_get(zx_ld_parsed, "db", nothing) is not nothing then
            set zx_ld_db_gen to zx_int_in_range(zx_get(zx_ld_parsed.db, "generation", 0), 0, MAX_SAFE_INTEGER)
            set zx_ld_head to zx_rollback_head_read(zx_ld_path_used)
            if zx_ld_db_gen is not nothing and zx_ld_head.ok is yes and (zx_ld_head.present is no or zx_ld_db_gen > zx_ld_head.generation) and zx_get(zx_ld_parsed, "checksum", "") is not "" then
                set zx_ld_head_saved to zx_rollback_head_write(zx_ld_path_used, zx_ld_db_gen, zx_ld_parsed.checksum, zx_effective_token("head-load-" + zx_ld_path_used))
                if zx_get(zx_ld_head_saved, "ok", no) is no then
                    set zx_ld_parsed.ok to no
                    set zx_ld_parsed.corrupt to no
                    set zx_ld_parsed.rollback to yes
                    set zx_ld_parsed.rollback_persist to yes
                    set zx_ld_parsed.db to nothing
                    set zx_ld_parsed.message to "cannot persist rollback protection metadata: " + zx_text_or(zx_get(zx_ld_head_saved, "message", ""), "write failed")
                end
            end
        end
        give back zx_ld_parsed
    end
    to zx_restore_detached_state_file(zx_rds_tomb, zx_rds_path, zx_rds_limit)
        if not is_text(zx_rds_tomb) or zx_rds_tomb is "" or not is_text(zx_rds_path) or zx_rds_path is "" then
            give back no
        end
        if zx_state_namespace_allowed(zx_rds_tomb) is no or zx_state_namespace_allowed(zx_rds_path) is no then
            give back no
        end
        if zx_lstat_basic(zx_rds_path) is not nothing then
            give back no
        end
        set zx_rds_read to zx_read_bounded_regular_file(zx_rds_tomb, zx_rds_limit)
        if zx_rds_read.ok is no then
            give back no
        end
        if zx_create_private_file(zx_rds_path, zx_rds_read.text) is no then
            give back no
        end
        zx_remove_exact_private_text_limited(zx_rds_tomb, zx_rds_read.text, zx_rds_limit)
        give back yes
    end
    to zx_write_text_atomic(zx_wa_path, zx_wa_text, zx_wa_token)
        if not is_text(zx_wa_text) then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: "file content must be text"}
        end
        if not is_text(zx_wa_path) or zx_wa_path is "" then
            give back {ok: no, path: "", message: "state path must be text"}
        end
        set zx_wa_pre to zx_resolve_target_path(zx_wa_path)
        if zx_wa_pre.ok is no then
            give back {ok: no, path: zx_wa_pre.path, message: zx_wa_pre.message}
        end
        if zx_app_state_target_allowed(zx_wa_pre.path) is no then
            give back {ok: no, path: zx_wa_pre.path, message: "path is not an allowed app state file"}
        end
        set zx_wa_lock_token to zx_effective_token(zx_wa_token)
        set zx_wa_lock_path to zx_wa_pre.path + LOCK_SUFFIX
        set zx_wa_lock_owned to no
        set zx_wa_acquired to nothing
        set zx_wa_existing_lock to zx_lock_read(zx_wa_lock_path)
        if zx_wa_existing_lock.ok is yes then
            set zx_wa_existing_owner to zx_wa_existing_lock.owner
            if zx_get(zx_wa_existing_owner, "token", "") is zx_wa_lock_token and zx_get(zx_wa_existing_owner, "pid", 0) is zx_current_pid() and zx_get(zx_wa_existing_owner, "started", nothing) is zx_proc_start_time(zx_current_pid()) then
                set zx_wa_lock_owned to yes
            end
        end
        if zx_wa_lock_owned is no then
            set zx_wa_acquired to zx_acquire_lock(zx_wa_lock_path, zx_wa_lock_token)
            if zx_wa_acquired.ok is no then
                give back {ok: no, path: zx_wa_pre.path, message: "cannot lock state file: " + zx_wa_acquired.message}
            end
        end
        set zx_wa_result to zx_write_text_atomic_inner(zx_wa_pre.path, zx_wa_text, zx_wa_lock_token)
        if zx_wa_lock_owned is no and zx_wa_acquired is not nothing then
            zx_release_lock(zx_wa_acquired)
        end
        give back zx_wa_result
    end
    to zx_write_text_atomic_inner(zx_wa_path, zx_wa_text, zx_wa_token)
        give back zx_write_text_atomic_inner_hooked(zx_wa_path, zx_wa_text, zx_wa_token, {})
    end
    to zx_atomic_rollback_published(zx_arp_path, zx_arp_new, zx_arp_tomb, zx_arp_old)
        // Remove only the exact newly published bytes, then restore the old
        // detached inode through the exclusive no-clobber restore path. A
        // concurrent replacement at the live path is preserved untouched; the
        // old tombstone is removed only when it still carries the exact old
        // bytes so a failed write never leaves an orphaned tombstone.
        set zx_arp_removed to no
        if zx_remove_exact_private_text_limited(zx_arp_path, zx_arp_new, MAX_DB_BYTES) is yes then
            set zx_arp_removed to yes
        end
        if zx_arp_removed is yes then
            if zx_restore_detached_state_file(zx_arp_tomb, zx_arp_path, MAX_DB_BYTES) is yes then
                give back {restored: yes, cleaned: yes}
            end
        end
        set zx_arp_cleaned to no
        if zx_remove_exact_private_text_limited(zx_arp_tomb, zx_arp_old, MAX_DB_BYTES) is yes then
            set zx_arp_cleaned to yes
        end
        give back {restored: no, cleaned: zx_arp_cleaned}
    end
    to zx_write_text_atomic_inner_hooked(zx_wa_path, zx_wa_text, zx_wa_token, zx_wa_hooks)
        if not is_text(zx_wa_text) then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: "file content must be text"}
        end
        set zx_wa_target to zx_resolve_target_path(zx_wa_path)
        if zx_wa_target.ok is no then
            give back {ok: no, path: zx_text_or(zx_wa_path, ""), message: zx_wa_target.message}
        end
        set zx_wa_path to zx_wa_target.path
        if zx_app_state_target_allowed(zx_wa_path) is no then
            give back {ok: no, path: zx_wa_path, message: "path is not an allowed app state file"}
        end
        if zx_wa_target.exists is no then
            // A missing target is published directly with O_CREAT|O_EXCL.
            // There is no temp-and-rename window that could clobber a file
            // created concurrently at this path.
            if zx_create_private_file(zx_wa_path, zx_wa_text) is no then
                give back {ok: no, path: zx_wa_path, message: "cannot create " + zx_wa_path}
            end
            give back {ok: yes, path: zx_wa_path, message: ""}
        end
        if zx_stat_private_for_path(zx_wa_path, zx_wa_target.stat) is no then
            give back {ok: no, path: zx_wa_path, message: "existing file permissions are not private"}
        end
        // Without an atomic no-replace/exchange primitive, never issue a
        // clobbering rename over a path that could have been swapped. Detach
        // the verified inode to a unique tombstone, verify that exact inode
        // moved, publish the new content with O_CREAT|O_EXCL, then remove the
        // tombstone only if it still carries the exact old bytes. A raced
        // replacement is restored/preserved and never overwritten.
        set zx_wa_token to zx_effective_token(zx_wa_token)
        set zx_wa_hook_before to zx_get(zx_wa_hooks, "replace_before_detach", "")
        if is_text(zx_wa_hook_before) and zx_wa_hook_before is not "" then
            try
                files.rename(zx_wa_hook_before, zx_wa_path)
            catch zx_wa_hook_before_problem
            end
        end
        set zx_wa_tomb to zx_wa_path + ".replace." + hash.sha256(zx_wa_token + ":" + zx_unique_token())
        if zx_lstat_basic(zx_wa_tomb) is not nothing then
            give back {ok: no, path: zx_wa_path, message: "replacement tombstone already exists"}
        end
        set zx_wa_detached to no
        try
            files.rename(zx_wa_path, zx_wa_tomb)
            set zx_wa_detached to yes
        catch error of Error zx_wa_detach_problem
            set zx_wa_detached to no
        end
        if zx_wa_detached is no then
            give back {ok: no, path: zx_wa_path, message: "cannot detach existing target safely"}
        end
        set zx_wa_tomb_status to zx_regular_file_status(zx_wa_tomb)
        if zx_wa_tomb_status.exists is no or zx_wa_tomb_status.ok is no or zx_stat_private_for_path(zx_wa_tomb, zx_get(zx_wa_tomb_status, "stat", nothing)) is no then
            zx_restore_detached_state_file(zx_wa_tomb, zx_wa_path, MAX_DB_BYTES)
            give back {ok: no, path: zx_wa_path, message: "existing target changed while writing"}
        end
        if zx_stat_identity_matches(zx_wa_target.stat, zx_get(zx_wa_tomb_status, "stat", nothing)) is no then
            // The path was swapped before detach; restore the raced file
            // without clobbering any newer live path.
            zx_restore_detached_state_file(zx_wa_tomb, zx_wa_path, MAX_DB_BYTES)
            give back {ok: no, path: zx_wa_path, message: "existing target identity changed while writing"}
        end
        set zx_wa_old_read to zx_read_bounded_regular_file(zx_wa_tomb, MAX_DB_BYTES)
        if zx_wa_old_read.ok is no then
            zx_restore_detached_state_file(zx_wa_tomb, zx_wa_path, MAX_DB_BYTES)
            give back {ok: no, path: zx_wa_path, message: "existing target could not be verified while writing"}
        end
        set zx_wa_hook_after to zx_get(zx_wa_hooks, "replace_after_detach", "")
        if is_text(zx_wa_hook_after) and zx_wa_hook_after is not "" then
            try
                files.write(zx_wa_path, zx_wa_hook_after)
            catch zx_wa_hook_after_problem
            end
        end
        if zx_lstat_basic(zx_wa_path) is not nothing then
            // A concurrent replacement is live; discard only our detached
            // verified old inode if it still carries the exact old bytes.
            zx_remove_exact_private_text_limited(zx_wa_tomb, zx_wa_old_read.text, MAX_DB_BYTES)
            give back {ok: no, path: zx_wa_path, message: "concurrent replacement appeared while writing"}
        end
        if zx_create_private_file(zx_wa_path, zx_wa_text) is no then
            // Restore the detached previous target only if the live path is
            // still free; a concurrent replacement is preserved untouched.
            if zx_lstat_basic(zx_wa_path) is nothing then
                zx_create_private_file(zx_wa_path, zx_wa_old_read.text)
            end
            zx_remove_exact_private_text_limited(zx_wa_tomb, zx_wa_old_read.text, MAX_DB_BYTES)
            give back {ok: no, path: zx_wa_path, message: "cannot replace " + zx_wa_path}
        end
        set zx_wa_final to zx_regular_file_status(zx_wa_path)
        set zx_wa_final_ok to yes
        if zx_wa_final.ok is no or zx_wa_final.exists is no or zx_stat_private_for_path(zx_wa_path, zx_get(zx_wa_final, "stat", nothing)) is no then
            set zx_wa_final_ok to no
        end
        if zx_get(zx_wa_hooks, "fail_after_publish", no) is yes then
            set zx_wa_final_ok to no
        end
        if zx_wa_final_ok is no then
            set zx_wa_rb to zx_atomic_rollback_published(zx_wa_path, zx_wa_text, zx_wa_tomb, zx_wa_old_read.text)
            if zx_wa_rb.restored is yes then
                give back {ok: no, path: zx_wa_path, message: "written file permissions are not private; previous content restored"}
            end
            give back {ok: no, path: zx_wa_path, message: "written file permissions are not private"}
        end
        set zx_wa_tomb_removed to yes
        if zx_get(zx_wa_hooks, "fail_tombstone_remove", no) is yes then
            set zx_wa_tomb_removed to no
        else if zx_remove_exact_private_text_limited(zx_wa_tomb, zx_wa_old_read.text, MAX_DB_BYTES) is no then
            set zx_wa_tomb_removed to no
        end
        if zx_wa_tomb_removed is no then
            set zx_wa_rb to zx_atomic_rollback_published(zx_wa_path, zx_wa_text, zx_wa_tomb, zx_wa_old_read.text)
            if zx_wa_rb.restored is yes then
                give back {ok: no, path: zx_wa_path, message: "cannot remove replacement tombstone; previous content restored"}
            end
            give back {ok: no, path: zx_wa_path, message: "cannot remove replacement tombstone"}
        end
        give back {ok: yes, path: zx_wa_path, message: ""}
    end
    to zx_merge_databases(zx_md_disk, zx_md_incoming, zx_md_base, zx_md_deletions)
        set zx_md_map to collections.defaultdict(nothing)
        for each zx_md_disk_entry in zx_md_disk.entries
            set zx_md_norm to zx_normalize_entry(zx_md_disk_entry)
            if zx_md_norm is not nothing then
                set zx_md_map to collections.put(zx_md_map, zx_md_norm.path, zx_md_norm)
            end
        end
        set zx_md_base_map to collections.defaultdict(nothing)
        set zx_md_has_base to is_record(zx_md_base)
        if zx_md_has_base is yes then
            for each zx_md_base_entry in zx_md_base.entries
                set zx_md_base_norm to zx_normalize_entry(zx_md_base_entry)
                if zx_md_base_norm is not nothing then
                    set zx_md_base_map to collections.put(zx_md_base_map, zx_md_base_norm.path, zx_md_base_norm)
                end
            end
        end
        for each zx_md_incoming_entry in zx_md_incoming.entries
            set zx_md_inc to zx_normalize_entry(zx_md_incoming_entry)
            if zx_md_inc is not nothing then
                set zx_md_existing to collections.get(zx_md_map, zx_md_inc.path).value
                if zx_md_existing is nothing then
                    set zx_md_map to collections.put(zx_md_map, zx_md_inc.path, zx_md_inc)
                else
                    set zx_md_new_rank to zx_md_existing.rank
                    if zx_md_has_base is yes then
                        set zx_md_base_entry to collections.get(zx_md_base_map, zx_md_inc.path).value
                        if zx_md_base_entry is nothing then
                            set zx_md_new_rank to zx_md_existing.rank + zx_md_inc.rank
                        else
                            set zx_md_new_rank to zx_md_existing.rank + (zx_md_inc.rank - zx_md_base_entry.rank)
                        end
                    else
                        set zx_md_new_rank to zx_max_num(zx_md_existing.rank, zx_md_inc.rank)
                    end
                    if zx_md_new_rank < 0 then
                        set zx_md_new_rank to 0
                    end
                    if zx_md_new_rank > MAX_RANK then
                        set zx_md_new_rank to MAX_RANK
                    end
                    set zx_md_new_last to zx_max_num(zx_md_existing.last_accessed, zx_md_inc.last_accessed)
                    set zx_md_merged to {path: zx_md_inc.path, rank: zx_md_new_rank, last_accessed: zx_md_new_last}
                    set zx_md_map to collections.put(zx_md_map, zx_md_inc.path, zx_md_merged)
                end
            end
        end
        set zx_md_deleted_map to collections.defaultdict(no)
        for each zx_md_deleted in zx_md_deletions
            if is_text(zx_md_deleted) then
                set zx_md_deleted_map to collections.put(zx_md_deleted_map, zx_md_deleted, yes)
            end
        end
        set zx_md_out to []
        for each zx_md_pair in zx_md_map.entries
            if collections.get(zx_md_deleted_map, zx_md_pair[0]).value is not yes then
                set zx_md_out to push(zx_md_out, zx_md_pair[1])
            end
        end
        give back zx_normalize_db(zx_md_out, 0)
    end
    to zx_save_database_inner(zx_si_db, zx_si_path, zx_si_opts, zx_si_token, zx_si_now)
        set zx_si_incoming to zx_normalize_db(zx_si_db, zx_si_now)
        set zx_si_current to nothing
        set zx_si_current_text to ""
        set zx_si_existed to no
        set zx_si_loaded to zx_load_database(zx_si_path)
        if zx_si_loaded.invalid_path is yes then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_si_loaded.message}
        end
        if zx_get(zx_si_loaded, "key_error", no) is yes then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_si_loaded.message}
        end
        if zx_get(zx_si_loaded, "rollback", no) is yes then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_si_loaded.message}
        end
        if zx_si_loaded.missing is no then
            set zx_si_existed to yes
            if zx_si_loaded.db is not nothing then
                set zx_si_current to zx_si_loaded.db
            end
            if is_text(zx_get(zx_si_loaded, "raw", "")) then
                set zx_si_current_text to zx_get(zx_si_loaded, "raw", "")
            end
        end
        set zx_si_result to zx_si_incoming
        set zx_si_merged to no
        if zx_get(zx_si_opts, "merge", yes) is not no and zx_si_current is not nothing then
            set zx_si_result to zx_merge_databases(zx_si_current, zx_si_incoming, zx_get(zx_si_opts, "base", nothing), zx_list_or(zx_get(zx_si_opts, "deletions", [])))
            set zx_si_merged to yes
        end
        set zx_si_backup to zx_si_path + BACKUP_SUFFIX
        set zx_si_wrote_backup to no
        if zx_get(zx_si_opts, "backup", yes) is not no and zx_si_existed is yes and zx_si_current_text is not "" and zx_si_loaded.ok is yes then
            set zx_si_backup_write to zx_write_text_atomic(zx_si_backup, zx_si_current_text, zx_si_token)
            if zx_si_backup_write.ok is no then
                give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: "cannot write database backup: " + zx_si_backup_write.message}
            end
            set zx_si_wrote_backup to yes
        end
        set zx_si_key_pre to zx_integrity_key_status_at(zx_integrity_key_path())
        set zx_si_key_was_missing to no
        if zx_si_key_pre.ok is no and (zx_si_key_pre.state is "missing" or zx_si_key_pre.state is "incomplete") then
            set zx_si_key_was_missing to yes
        end
        if zx_integrity_key() is "" then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: "integrity key is unavailable"}
        end
        set zx_si_head to zx_rollback_head_read(zx_si_path)
        if zx_si_head.ok is no then
            // A freshly generated key cannot authenticate an orphaned rollback
            // floor left by a deleted key. When no database or backup exists
            // to replay, the unauthenticated orphan is superseded by the new
            // signed floor; all other authentication failures stay fail-closed.
            set zx_si_backup_present to zx_lstat_basic(zx_si_path + BACKUP_SUFFIX) is not nothing
            if zx_si_existed is no and zx_si_backup_present is no then
                set zx_si_head to {ok: yes, present: no, generation: 0, checksum: "", message: ""}
            else
                give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: zx_si_head.message}
            end
        end
        set zx_si_next_gen to zx_get(zx_si_head, "generation", 0) + 1
        if zx_si_current is not nothing then
            set zx_si_cur_gen to zx_int_in_range(zx_get(zx_si_current, "generation", 0), 0, MAX_SAFE_INTEGER)
            if zx_si_cur_gen is not nothing and zx_si_cur_gen >= zx_si_next_gen then
                set zx_si_next_gen to zx_si_cur_gen + 1
            end
        end
        if zx_si_next_gen > MAX_SAFE_INTEGER then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: "database generation overflow"}
        end
        set zx_si_result.generation to zx_si_next_gen
        set zx_si_norm to zx_normalize_db(zx_si_result, 0)
        set zx_si_text to zx_format_database(zx_si_result)
        if zx_byte_length(zx_si_text) > MAX_DB_BYTES then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: "database is too large to write"}
        end
        set zx_si_write to zx_write_text_atomic(zx_si_path, zx_si_text, zx_si_token)
        if zx_si_write.ok is no then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: zx_si_write.message}
        end
        set zx_si_body to json.stringify({format: DB_FORMAT, version: DB_VERSION, updated: zx_si_norm.updated, generation: zx_si_norm.generation, entries: zx_si_norm.entries})
        set zx_si_checksum to zx_db_checksum(zx_si_body)
        set zx_si_head_write to zx_rollback_head_write(zx_si_path, zx_si_result.generation, zx_si_checksum, zx_si_token)
        if zx_si_head_write.ok is no then
            give back {ok: no, path: zx_si_path, bytes: 0, checksum: "", backup: "", merged: zx_si_merged, message: zx_si_head_write.message}
        end
        give back {ok: yes, path: zx_si_path, bytes: zx_byte_length(zx_si_text), checksum: zx_si_checksum, backup: zx_si_backup, wrote_backup: zx_si_wrote_backup, merged: zx_si_merged, message: ""}
    end
    to zx_save_database(zx_sd_db, zx_sd_path, zx_sd_options)
        set zx_sd_opts to zx_record_or(zx_sd_options)
        if not is_text(zx_sd_path) or zx_sd_path is "" then
            give back {ok: no, path: "", bytes: 0, checksum: "", backup: "", merged: no, message: "database path must be text"}
        end
        set zx_sd_now to zx_int_in_range(zx_get(zx_sd_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_sd_now is nothing then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: no, message: "invalid database timestamp"}
        end
        set zx_sd_target to zx_resolve_target_path(zx_sd_path)
        if zx_sd_target.ok is no then
            give back {ok: no, path: zx_text_or(zx_sd_path, ""), bytes: 0, checksum: "", backup: "", merged: no, message: zx_sd_target.message}
        end
        set zx_sd_path to zx_sd_target.path
        if zx_app_state_target_allowed(zx_sd_path) is no then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: no, message: "database path is not an allowed app state file"}
        end
        set zx_sd_token to zx_effective_token(zx_text_or(zx_get(zx_sd_opts, "token", ""), ""))
        set zx_sd_lock_path to zx_sd_path + LOCK_SUFFIX
        set zx_sd_lock to zx_acquire_lock(zx_sd_lock_path, zx_sd_token)
        if zx_sd_lock.ok is no then
            give back {ok: no, path: zx_sd_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_sd_lock.message}
        end
        set zx_sd_result to zx_save_database_inner(zx_sd_db, zx_sd_path, zx_sd_opts, zx_sd_lock.token, zx_sd_now)
        zx_release_lock(zx_sd_lock)
        give back zx_sd_result
    end
    to zx_rebuild_database_locked(zx_rdb_path, zx_rdb_options)
        // Doctor rebuild must reload and rewrite under one database lock so a
        // concurrent add between open_database and rebuild cannot be lost.
        set zx_rdb_opts to zx_record_or(zx_rdb_options)
        if not is_text(zx_rdb_path) or zx_rdb_path is "" then
            give back {ok: no, path: "", bytes: 0, checksum: "", backup: "", merged: no, message: "database path must be text"}
        end
        set zx_rdb_now to zx_int_in_range(zx_get(zx_rdb_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_rdb_now is nothing then
            give back {ok: no, path: zx_rdb_path, bytes: 0, checksum: "", backup: "", merged: no, message: "invalid database timestamp"}
        end
        set zx_rdb_target to zx_resolve_target_path(zx_rdb_path)
        if zx_rdb_target.ok is no then
            give back {ok: no, path: zx_text_or(zx_rdb_path, ""), bytes: 0, checksum: "", backup: "", merged: no, message: zx_rdb_target.message}
        end
        set zx_rdb_path to zx_rdb_target.path
        set zx_rdb_token to zx_effective_token(zx_text_or(zx_get(zx_rdb_opts, "token", ""), ""))
        set zx_rdb_lock to zx_acquire_lock(zx_rdb_path + LOCK_SUFFIX, zx_rdb_token)
        if zx_rdb_lock.ok is no then
            give back {ok: no, path: zx_rdb_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_rdb_lock.message}
        end
        set zx_rdb_loaded to zx_load_database(zx_rdb_path)
        if zx_get(zx_rdb_loaded, "invalid_path", no) is yes or zx_get(zx_rdb_loaded, "key_error", no) is yes or zx_get(zx_rdb_loaded, "rollback", no) is yes then
            zx_release_lock(zx_rdb_lock)
            give back {ok: no, path: zx_rdb_path, bytes: 0, checksum: "", backup: "", merged: no, message: zx_rdb_loaded.message}
        end
        if zx_get(zx_rdb_loaded, "ok", no) is no and zx_get(zx_rdb_loaded, "missing", no) is no then
            zx_release_lock(zx_rdb_lock)
            give back {ok: no, path: zx_rdb_path, bytes: 0, checksum: "", backup: "", merged: no, message: "cannot reload database for rebuild: " + zx_text_or(zx_get(zx_rdb_loaded, "message", ""), "unreadable database")}
        end
        set zx_rdb_db to zx_get(zx_rdb_loaded, "db", nothing)
        if zx_rdb_db is nothing then
            set zx_rdb_db to zx_empty_db(zx_rdb_now)
        end
        set zx_rdb_result to zx_save_database_inner(zx_rdb_db, zx_rdb_path, {merge: no, backup: yes, token: zx_rdb_lock.token, now: zx_rdb_now}, zx_rdb_lock.token, zx_rdb_now)
        zx_release_lock(zx_rdb_lock)
        give back zx_rdb_result
    end
    to zx_str_stream_fd_text(zx_ssft_fd_path, zx_ssft_limit)
        set zx_ssft_valid to zx_valid_read_limit(zx_ssft_limit)
        if zx_ssft_valid is nothing then
            give back {ok: no, text: "", too_large: no, invalid_limit: yes, message: "invalid read limit"}
        end
        set zx_ssft_limit to zx_ssft_valid
        if not is_text(zx_ssft_fd_path) or zx_ssft_fd_path is "" then
            give back {ok: no, text: "", too_large: no, message: "cannot read pinned file"}
        end
        set zx_ssft_stream to nothing
        try
            set zx_ssft_stream to files.open_lines(zx_ssft_fd_path)
        catch error of Error zx_ssft_open_problem
            set zx_ssft_stream to nothing
        end
        if zx_ssft_stream is nothing then
            give back {ok: no, text: "", too_large: no, message: "cannot read pinned file"}
        end
        set zx_ssft_lines to []
        set zx_ssft_bytes to 0
        set zx_ssft_failed to ""
        set zx_ssft_keep to yes
        while zx_ssft_keep is yes
            set zx_ssft_line to nothing
            try
                set zx_ssft_line to files.next_line(zx_ssft_stream)
            catch error of Error zx_ssft_next_problem
                set zx_ssft_failed to "read"
                set zx_ssft_keep to no
            end
            if zx_ssft_failed is "" then
                if zx_ssft_line is nothing then
                    set zx_ssft_keep to no
                else if is_text(zx_ssft_line) is no then
                    set zx_ssft_failed to "read"
                    set zx_ssft_keep to no
                else
                    set zx_ssft_line_bytes to zx_byte_length(zx_ssft_line)
                    if zx_ssft_line_bytes > zx_ssft_limit or zx_ssft_line_bytes > MAX_STREAM_LINE_BYTES then
                        set zx_ssft_failed to "too_large"
                        set zx_ssft_keep to no
                    else
                        if length(zx_ssft_lines) > 0 then
                            set zx_ssft_bytes to zx_ssft_bytes + 1
                        end
                        set zx_ssft_bytes to zx_ssft_bytes + zx_ssft_line_bytes
                        if zx_ssft_bytes > zx_ssft_limit then
                            set zx_ssft_failed to "too_large"
                            set zx_ssft_keep to no
                        else
                            set zx_ssft_lines to push(zx_ssft_lines, zx_ssft_line)
                        end
                    end
                end
            end
        end
        try
            files.close(zx_ssft_stream)
        catch error of Error zx_ssft_close_problem
        end
        if zx_ssft_failed is "too_large" then
            give back {ok: no, text: "", too_large: yes, message: "file is too large"}
        end
        if zx_ssft_failed is not "" then
            give back {ok: no, text: "", too_large: no, message: "cannot read pinned file"}
        end
        give back {ok: yes, text: text.join(zx_ssft_lines, "\n"), too_large: no, message: ""}
    end
    to zx_anchor_still_at_path(zx_asap_anchor, zx_asap_path, zx_asap_private)
        if not is_record(zx_asap_anchor) or zx_get(zx_asap_anchor, "ok", no) is no then
            give back no
        end
        if not is_text(zx_asap_path) or zx_asap_path is "" then
            give back no
        end
        set zx_asap_fd to zx_get(zx_asap_anchor, "fd_path", "")
        if not is_text(zx_asap_fd) or zx_asap_fd is "" then
            give back no
        end
        set zx_asap_status to zx_regular_file_status(zx_asap_path)
        if zx_asap_status.exists is no or zx_asap_status.ok is no then
            give back no
        end
        if zx_asap_private is yes and zx_stat_private_for_path(zx_asap_path, zx_asap_status.stat) is no then
            give back no
        end
        if zx_stat_identity_matches(zx_get(zx_asap_anchor, "stat", nothing), zx_asap_status.stat) is no then
            give back no
        end
        try
            if path.same_file(zx_asap_fd, zx_asap_path) is no then
                give back no
            end
        catch error of Error zx_asap_same_problem
            give back no
        end
        give back yes
    end
    to zx_quarantine(zx_qu_path, zx_qu_raw, zx_qu_token)
        if zx_app_state_target_allowed(zx_qu_path) is no then
            give back ""
        end
        set zx_qu_target_info to zx_resolve_target_path(zx_qu_path)
        if zx_qu_target_info.ok is no or zx_qu_target_info.exists is no then
            give back ""
        end
        set zx_qu_path to zx_qu_target_info.path
        if zx_stat_private_for_path(zx_qu_path, zx_qu_target_info.stat) is no then
            give back ""
        end
        set zx_qu_anchor to zx_anchor_regular_handle(zx_qu_path, yes)
        if zx_qu_anchor.ok is no then
            give back ""
        end
        // Read the exact pinned inode, not a re-resolved path, and verify the
        // observed corrupt bytes before detaching it.
        set zx_qu_pin_read to zx_str_stream_fd_text(zx_qu_anchor.fd_path, MAX_DB_BYTES)
        if zx_qu_pin_read.ok is no then
            zx_anchor_close(zx_qu_anchor)
            give back ""
        end
        if is_text(zx_qu_raw) and zx_qu_raw is not "" and zx_qu_pin_read.text is not zx_qu_raw then
            zx_anchor_close(zx_qu_anchor)
            give back ""
        end
        if zx_anchor_still_at_path(zx_qu_anchor, zx_qu_path, yes) is no then
            zx_anchor_close(zx_qu_anchor)
            give back ""
        end
        set zx_qu_token to zx_effective_token(zx_qu_token)
        set zx_qu_target to zx_qu_path + CORRUPT_SUFFIX + zx_qu_token
        if zx_lstat_basic(zx_qu_target) is not nothing then
            set zx_qu_target to zx_qu_path + CORRUPT_SUFFIX + zx_unique_token()
        end
        if zx_lstat_basic(zx_qu_target) is not nothing then
            zx_anchor_close(zx_qu_anchor)
            give back ""
        end
        // Recheck the pinned inode immediately before the path-based rename.
        if zx_anchor_still_at_path(zx_qu_anchor, zx_qu_path, yes) is no then
            zx_anchor_close(zx_qu_anchor)
            give back ""
        end
        try
            files.rename(zx_qu_path, zx_qu_target)
        catch error of Error zx_qu_rename_problem
            zx_anchor_close(zx_qu_anchor)
            give back ""
        end
        // Compare-and-rename postcondition: the detached tombstone must be the
        // exact inode pinned before the rename and still carry the same bytes.
        set zx_qu_ours to no
        try
            if path.same_file(zx_qu_anchor.fd_path, zx_qu_target) is yes then
                set zx_qu_post_read to zx_str_stream_fd_text(zx_qu_anchor.fd_path, MAX_DB_BYTES)
                if zx_qu_post_read.ok is yes and zx_qu_post_read.text is zx_qu_pin_read.text then
                    set zx_qu_ours to yes
                end
            end
        catch error of Error zx_qu_verify_problem
            set zx_qu_ours to no
        end
        zx_anchor_close(zx_qu_anchor)
        if zx_qu_ours is yes then
            give back zx_qu_target
        end
        // A raced replacement was renamed instead of our corrupt inode. Put it
        // back if the live path is free; never delete or overwrite a newer file.
        if zx_lstat_basic(zx_qu_path) is nothing then
            try
                files.rename(zx_qu_target, zx_qu_path)
            catch error of Error zx_qu_restore_problem
            end
        end
        give back ""
    end
    to zx_open_save_locked(zx_osl_db, zx_osl_path, zx_osl_opts, zx_osl_token, zx_osl_now, zx_osl_recheck)
        set zx_osl_lock to zx_acquire_lock(zx_osl_path + LOCK_SUFFIX, zx_osl_token)
        if zx_osl_lock.ok is no then
            give back {ok: no, locked: yes, result: nothing, current: nothing, message: zx_osl_lock.message}
        end
        if zx_osl_recheck is yes then
            set zx_osl_load to zx_load_database(zx_osl_path)
            if zx_osl_load.ok is yes and zx_get(zx_osl_load, "corrupt", yes) is no and zx_get(zx_osl_load, "legacy", yes) is no then
                zx_release_lock(zx_osl_lock)
                give back {ok: yes, locked: no, result: nothing, current: zx_osl_load.db, message: ""}
            end
        end
        set zx_osl_result to zx_save_database_inner(zx_osl_db, zx_osl_path, zx_osl_opts, zx_osl_lock.token, zx_osl_now)
        zx_release_lock(zx_osl_lock)
        give back {ok: zx_osl_result.ok, locked: no, result: zx_osl_result, current: nothing, message: zx_osl_result.message}
    end
    to zx_open_database(zx_op_path, zx_op_options)
        set zx_op_opts to zx_record_or(zx_op_options)
        if not is_text(zx_op_path) or zx_op_path is "" then
            set zx_op_path to zx_option_db_path(zx_op_opts)
        end
        set zx_op_token to zx_effective_token(zx_text_or(zx_get(zx_op_opts, "token", ""), ""))
        set zx_op_now to zx_int_in_range(zx_get(zx_op_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_op_now is nothing then
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "error", message: "invalid database timestamp", saved: nothing}
        end
        // Preflight the path before reading so invalid metadata/permissions fail
        // closed (and can be quarantined under lock) even when the file body is
        // a perfectly valid legacy DB. This preserves the legacy-migration
        // contract while preventing unreadable/unsafe state paths from being
        // treated as a clean open.
        set zx_op_pre to zx_load_database(zx_op_path)
        if zx_get(zx_op_pre, "invalid_path", no) is yes then
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_get(zx_op_pre, "path", zx_op_path), quarantine: "", backup: "", source: "error", message: zx_op_pre.message, saved: nothing}
        end
        set zx_op_lock to zx_acquire_lock(zx_op_path + LOCK_SUFFIX, zx_op_token)
        if zx_op_lock.ok is no then
            if zx_get(zx_op_pre, "ok", no) is yes and zx_get(zx_op_pre, "legacy", no) is yes then
                give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: yes, migrated: no, db: zx_op_pre.db, path: zx_get(zx_op_pre, "path", zx_op_path), quarantine: "", backup: "", source: "legacy", message: "cannot migrate legacy database: " + zx_op_lock.message, saved: nothing}
            end
            if zx_get(zx_op_pre, "legacy", no) is no and (zx_get(zx_op_pre, "ok", no) is yes or zx_get(zx_op_pre, "missing", no) is yes) then
                // Lock contention on a valid native (or absent) database is
                // not corruption; report it as locked and leave the file alone.
                give back {ok: no, missing: zx_get(zx_op_pre, "missing", no), corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_get(zx_op_pre, "path", zx_op_path), quarantine: "", backup: "", source: "locked", locked: yes, message: "cannot lock database: " + zx_op_lock.message, saved: nothing}
            end
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_get(zx_op_pre, "path", zx_op_path), quarantine: "", backup: "", source: "corrupt", message: "cannot quarantine corrupt database: " + zx_op_lock.message, saved: nothing}
        end
        // Re-read under lock; this is the authoritative state.
        set zx_op_loaded to zx_load_database(zx_op_path)
        set zx_op_path to zx_get(zx_op_loaded, "path", zx_op_path)
        if zx_get(zx_op_loaded, "invalid_path", no) is yes then
            zx_release_lock(zx_op_lock)
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "error", message: zx_op_loaded.message, saved: nothing}
        end
        if zx_get(zx_op_loaded, "key_error", no) is yes then
            zx_release_lock(zx_op_lock)
            // Key loss/unavailability must never quarantine valid keyed data.
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "key", message: zx_op_loaded.message, saved: nothing, key_error: yes}
        end
        if zx_get(zx_op_loaded, "rollback", no) is yes then
            zx_release_lock(zx_op_lock)
            give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "rollback", message: zx_op_loaded.message, saved: nothing, rollback: yes}
        end
        if zx_op_loaded.ok is yes then
            if zx_op_loaded.legacy is yes and zx_get(zx_op_opts, "migrate", yes) is not no then
                set zx_op_saved to zx_save_database_inner(zx_op_loaded.db, zx_op_path, {merge: no, backup: yes, token: zx_op_lock.token, now: zx_op_now}, zx_op_lock.token, zx_op_now)
                zx_release_lock(zx_op_lock)
                if zx_op_saved.ok is no then
                    give back {ok: no, missing: no, corrupt: no, recovered: no, legacy: yes, migrated: no, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: zx_op_saved.backup, source: "legacy", message: "cannot migrate legacy database: " + zx_op_saved.message, saved: zx_op_saved}
                end
                give back {ok: yes, missing: no, corrupt: no, recovered: no, legacy: yes, migrated: yes, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: zx_op_saved.backup, source: "legacy", message: zx_op_loaded.message, saved: zx_op_saved}
            end
            zx_release_lock(zx_op_lock)
            give back {ok: yes, missing: no, corrupt: no, recovered: no, legacy: zx_op_loaded.legacy, migrated: no, db: zx_op_loaded.db, path: zx_op_path, quarantine: "", backup: "", source: "database", message: zx_op_loaded.message, saved: nothing}
        end
        if zx_op_loaded.missing is yes then
            zx_release_lock(zx_op_lock)
            give back {ok: yes, missing: yes, corrupt: no, recovered: no, legacy: no, migrated: no, db: zx_empty_db(zx_op_now), path: zx_op_path, quarantine: "", backup: "", source: "empty", message: "", saved: nothing}
        end
        set zx_op_cur to zx_op_loaded
        // Inspect the backup path before touching the corrupt file: an unsafe
        // backup leaf (for example a symlink) must fail closed without
        // quarantining or replacing state.
        set zx_op_backup_path to zx_op_path + BACKUP_SUFFIX
        set zx_op_backup_loaded to zx_load_database(zx_op_backup_path)
        if zx_get(zx_op_backup_loaded, "invalid_path", no) is yes then
            zx_release_lock(zx_op_lock)
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: zx_op_backup_path, source: "backup", message: "unsafe database backup path: " + zx_op_backup_loaded.message, saved: nothing}
        end
        // The corrupt/unsafe file is still present after taking the lock; quarantine
        // and backup inspect/restore/rebuild all happen while the lock is held.
        set zx_op_quarantine to zx_quarantine(zx_op_path, zx_get(zx_op_cur, "raw", ""), zx_op_lock.token)
        if zx_op_quarantine is "" then
            zx_release_lock(zx_op_lock)
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: "", backup: "", source: "corrupt", message: "cannot quarantine corrupt database: " + zx_op_cur.message, saved: nothing}
        end
        if zx_get(zx_op_backup_loaded, "invalid_path", no) is no and zx_op_backup_loaded.ok is yes then
            set zx_op_saved to zx_save_database_inner(zx_op_backup_loaded.db, zx_op_path, {merge: no, backup: no, token: zx_op_lock.token, now: zx_op_now}, zx_op_lock.token, zx_op_now)
            zx_release_lock(zx_op_lock)
            if zx_op_saved.ok is no then
                give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: zx_op_backup_loaded.legacy, migrated: no, db: zx_op_backup_loaded.db, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "backup", message: "cannot restore database backup: " + zx_op_saved.message, saved: zx_op_saved}
            end
            give back {ok: yes, missing: no, corrupt: yes, recovered: yes, legacy: zx_op_backup_loaded.legacy, migrated: no, db: zx_op_backup_loaded.db, path: zx_op_path, quarantine: zx_op_quarantine, backup: zx_op_backup_path, source: "backup", message: "restored database backup after: " + zx_op_cur.message, saved: zx_op_saved}
        end
        // Unverified or unparseable payloads are quarantined, never salvaged.
        // When the original problem was only invalid metadata/path constraints
        // (not a corrupt payload), fail closed after quarantining rather than
        // silently rebuilding a fresh DB in an unsafe location.
        if zx_get(zx_op_cur, "invalid_path", no) is yes then
            zx_release_lock(zx_op_lock)
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: nothing, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "corrupt", message: "quarantined unsafe database state: " + zx_op_cur.message, saved: nothing}
        end
        set zx_op_empty to zx_empty_db(zx_op_now)
        set zx_op_saved to zx_save_database_inner(zx_op_empty, zx_op_path, {merge: no, backup: no, token: zx_op_lock.token, now: zx_op_now}, zx_op_lock.token, zx_op_now)
        zx_release_lock(zx_op_lock)
        if zx_op_saved.ok is no then
            give back {ok: no, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: zx_op_empty, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "empty", message: "cannot rebuild database: " + zx_op_saved.message, saved: zx_op_saved}
        end
        give back {ok: yes, missing: no, corrupt: yes, recovered: no, legacy: no, migrated: no, db: zx_op_empty, path: zx_op_path, quarantine: zx_op_quarantine, backup: "", source: "empty", message: "quarantined corrupt database after: " + zx_op_cur.message, saved: zx_op_saved}
    end

    // ---- Visits and persistent updates -----------------------------------
    to zx_add_visit(zx_av_db, zx_av_path, zx_av_now, zx_av_options)
        set zx_av_opts to zx_record_or(zx_av_options)
        set zx_av_now_i to zx_int_in_range(zx_av_now, 0, MAX_SAFE_INTEGER)
        if zx_av_now_i is nothing then
            give back {ok: no, excluded: no, db: zx_normalize_db(zx_av_db, 0), entry: nothing, score: 0, message: "invalid visit timestamp"}
        end
        set zx_av_norm to zx_normalize_db(zx_av_db, zx_av_now_i)
        set zx_av_clean to zx_normalize_path(zx_av_path, zx_av_opts)
        if zx_av_clean is "" then
            give back {ok: no, excluded: no, db: zx_av_norm, entry: nothing, score: 0, message: "absolute directory path is required"}
        end
        set zx_av_patterns to zx_list_or(zx_get(zx_av_opts, "exclusions", []))
        if zx_excluded(zx_av_clean, zx_av_patterns) then
            give back {ok: yes, excluded: yes, db: zx_av_norm, entry: nothing, score: 0, message: "directory is excluded"}
        end
        set zx_av_now to zx_av_now_i
        set zx_av_increment to zx_int_in_range(zx_get(zx_av_opts, "increment", DEFAULT_SCORE_INCREMENT), 1, MAX_RANK)
        if zx_av_increment is nothing then
            give back {ok: no, excluded: no, db: zx_av_norm, entry: nothing, score: 0, message: "invalid score increment"}
        end
        set zx_av_existing to zx_find_entry(zx_av_norm.entries, zx_av_clean)
        set zx_av_entries to zx_av_norm.entries
        if zx_av_existing is nothing then
            set zx_av_entries to zx_upsert_entry(zx_av_entries, {path: zx_av_clean, rank: zx_av_increment, last_accessed: zx_av_now}, "max")
        else
            set zx_av_entries to zx_upsert_entry(zx_av_entries, {path: zx_av_clean, rank: zx_av_existing.rank + zx_av_increment, last_accessed: zx_av_now}, "max")
        end
        set zx_av_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_av_now, entries: zx_av_entries}, zx_av_now)
        set zx_av_entry to zx_find_entry(zx_av_newdb.entries, zx_av_clean)
        give back {ok: yes, excluded: no, db: zx_av_newdb, entry: zx_av_entry, score: zx_frecency(zx_av_entry, zx_av_now), message: ""}
    end
    to zx_add_persistent(zx_ap_path, zx_ap_options)
        set zx_ap_opts to zx_record_or(zx_ap_options)
        set zx_ap_db_path to zx_option_db_path(zx_ap_opts)
        set zx_ap_now to zx_int_in_range(zx_get(zx_ap_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_ap_now is nothing then
            give back {ok: no, excluded: no, db: nothing, entry: nothing, score: 0, saved: nothing, message: "invalid visit timestamp"}
        end
        set zx_ap_token to zx_effective_token(zx_text_or(zx_get(zx_ap_opts, "token", ""), ""))
        set zx_ap_opened to zx_open_database(zx_ap_db_path, {now: zx_ap_now, token: zx_ap_token, migrate: yes})
        if zx_ap_opened.ok is no then
            give back {ok: no, excluded: no, db: nothing, entry: nothing, score: 0, saved: nothing, message: zx_ap_opened.message}
        end
        set zx_ap_base to zx_ap_opened.db
        set zx_ap_added to zx_add_visit(zx_ap_base, zx_ap_path, zx_ap_now, zx_ap_opts)
        if zx_ap_added.ok is no then
            give back {ok: no, excluded: no, db: zx_ap_base, entry: nothing, score: 0, saved: nothing, message: zx_ap_added.message}
        end
        if zx_ap_added.excluded is yes then
            give back {ok: yes, excluded: yes, db: zx_ap_base, entry: nothing, score: 0, saved: nothing, message: zx_ap_added.message}
        end
        set zx_ap_saved to zx_save_database(zx_ap_added.db, zx_ap_db_path, {merge: zx_get(zx_ap_opts, "merge", yes), base: zx_ap_base, token: zx_ap_token, now: zx_ap_now, backup: yes})
        if zx_ap_saved.ok is no then
            give back {ok: no, excluded: no, db: zx_ap_added.db, entry: zx_ap_added.entry, score: zx_ap_added.score, saved: zx_ap_saved, message: zx_ap_saved.message}
        end
        give back {ok: yes, excluded: no, db: zx_ap_added.db, entry: zx_ap_added.entry, score: zx_ap_added.score, saved: zx_ap_saved, message: zx_ap_opened.message}
    end
    to zx_remove_persistent(zx_rp_path, zx_rp_options)
        set zx_rp_opts to zx_record_or(zx_rp_options)
        set zx_rp_db_path to zx_option_db_path(zx_rp_opts)
        set zx_rp_now to zx_int_in_range(zx_get(zx_rp_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_rp_now is nothing then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: "invalid visit timestamp"}
        end
        set zx_rp_token to zx_effective_token(zx_text_or(zx_get(zx_rp_opts, "token", ""), ""))
        set zx_rp_clean to zx_normalize_path(zx_rp_path, zx_rp_opts)
        if zx_rp_clean is "" then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: "absolute directory path is required"}
        end
        set zx_rp_opened to zx_open_database(zx_rp_db_path, {now: zx_rp_now, token: zx_rp_token, migrate: yes})
        if zx_rp_opened.ok is no then
            give back {ok: no, removed: no, db: nothing, saved: nothing, message: zx_rp_opened.message}
        end
        set zx_rp_base to zx_rp_opened.db
        set zx_rp_existing to zx_find_entry(zx_rp_base.entries, zx_rp_clean)
        if zx_rp_existing is nothing then
            give back {ok: yes, removed: no, db: zx_rp_base, saved: nothing, message: "directory is not in the database"}
        end
        set zx_rp_entries to zx_remove_entry(zx_rp_base.entries, zx_rp_clean)
        set zx_rp_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_rp_now, entries: zx_rp_entries}, zx_rp_now)
        set zx_rp_saved to zx_save_database(zx_rp_newdb, zx_rp_db_path, {merge: zx_get(zx_rp_opts, "merge", yes), base: zx_rp_base, deletions: [zx_rp_clean], token: zx_rp_token, now: zx_rp_now, backup: yes})
        if zx_rp_saved.ok is no then
            give back {ok: no, removed: no, db: zx_rp_newdb, saved: zx_rp_saved, message: zx_rp_saved.message}
        end
        give back {ok: yes, removed: yes, db: zx_rp_newdb, saved: zx_rp_saved, message: ""}
    end
    to zx_import_database(zx_id_file, zx_id_options)
        set zx_id_opts to zx_record_or(zx_id_options)
        set zx_id_db_path to zx_option_db_path(zx_id_opts)
        set zx_id_now to zx_int_in_range(zx_get(zx_id_opts, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_id_now is nothing then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: "invalid import timestamp"}
        end
        set zx_id_token to zx_effective_token(zx_text_or(zx_get(zx_id_opts, "token", ""), ""))
        set zx_id_loaded to zx_load_database(zx_id_file)
        if zx_id_loaded.db is nothing then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: zx_id_loaded.message}
        end
        set zx_id_opened to zx_open_database(zx_id_db_path, {now: zx_id_now, token: zx_id_token, migrate: yes})
        if zx_id_opened.ok is no then
            give back {ok: no, imported: 0, db: nothing, saved: nothing, message: zx_id_opened.message}
        end
        set zx_id_current to zx_id_opened.db
        set zx_id_entries to zx_id_current.entries
        set zx_id_patterns to zx_list_or(zx_get(zx_id_opts, "exclusions", []))
        set zx_id_prepared to []
        set zx_id_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        if length(zx_id_patterns) > 0 then
            set zx_id_prep_res to zx_prepare_exclusions_budget(zx_id_patterns, zx_id_budget)
            set zx_id_budget to zx_id_prep_res.budget
            set zx_id_prepared to zx_id_prep_res.prepared
            if zx_get(zx_id_budget, "exhausted", no) is yes then
                give back {ok: no, imported: 0, db: zx_id_current, saved: nothing, message: "exclusion work budget exceeded"}
            end
        end
        set zx_id_imported to 0
        for each zx_id_entry in zx_id_loaded.db.entries
            set zx_id_keep to yes
            if length(zx_id_prepared) > 0 then
                set zx_id_ex_res to zx_excluded_prepared_budget(zx_id_entry.path, zx_id_prepared, zx_id_budget)
                set zx_id_budget to zx_id_ex_res.budget
                if zx_get(zx_id_budget, "exhausted", no) is yes then
                    give back {ok: no, imported: 0, db: zx_id_current, saved: nothing, message: "exclusion work budget exceeded"}
                end
                if zx_id_ex_res.excluded is yes then
                    set zx_id_keep to no
                end
            end
            if zx_id_keep is yes then
                set zx_id_entries to push(zx_id_entries, zx_id_entry)
                set zx_id_imported to zx_id_imported + 1
            end
        end
        set zx_id_newdb to zx_normalize_db({format: DB_FORMAT, version: DB_VERSION, updated: zx_id_now, entries: zx_id_entries}, zx_id_now)
        set zx_id_saved to zx_save_database(zx_id_newdb, zx_id_db_path, {merge: zx_get(zx_id_opts, "merge", yes), base: zx_id_current, token: zx_id_token, now: zx_id_now, backup: yes})
        if zx_id_saved.ok is no then
            give back {ok: no, imported: zx_id_imported, db: zx_id_newdb, saved: zx_id_saved, message: zx_id_saved.message}
        end
        give back {ok: yes, imported: zx_id_imported, db: zx_id_newdb, saved: zx_id_saved, message: zx_id_loaded.message}
    end
    to zx_export_database(zx_xd_db, zx_xd_file, zx_xd_options)
        set zx_xd_opts to zx_record_or(zx_xd_options)
        if not is_text(zx_xd_file) or zx_xd_file is "" then
            give back {ok: no, path: "", bytes: 0, message: "export path must be text"}
        end
        set zx_xd_token to zx_effective_token(zx_text_or(zx_get(zx_xd_opts, "token", ""), ""))
        set zx_xd_limit to zx_int_in_range(zx_get(zx_xd_opts, "max_bytes", MAX_EXPORT_BYTES), 1, MAX_EXPORT_BYTES)
        if zx_xd_limit is nothing then
            set zx_xd_limit to MAX_EXPORT_BYTES
        end
        // Export must reject malformed database state loudly instead of
        // silently filtering entries and reporting a successful write.
        if not is_record(zx_xd_db) and not is_list(zx_xd_db) then
            give back {ok: no, path: zx_xd_file, bytes: 0, message: "export database must be a record or list"}
        end
        set zx_xd_raw_entries to []
        if is_record(zx_xd_db) then
            set zx_xd_fmt to zx_get(zx_xd_db, "format", "")
            if zx_xd_fmt is not "" and zx_xd_fmt is not DB_FORMAT then
                give back {ok: no, path: zx_xd_file, bytes: 0, message: "export database format is invalid"}
            end
            set zx_xd_ver_raw to zx_get(zx_xd_db, "version", DB_VERSION)
            if zx_int_in_range(zx_xd_ver_raw, 0, MAX_SAFE_INTEGER) is not DB_VERSION then
                give back {ok: no, path: zx_xd_file, bytes: 0, message: "export database version is unsupported"}
            end
            set zx_xd_entries_raw to zx_get(zx_xd_db, "entries", nothing)
            if not is_list(zx_xd_entries_raw) then
                give back {ok: no, path: zx_xd_file, bytes: 0, message: "export database entries must be a list"}
            end
            set zx_xd_raw_entries to zx_xd_entries_raw
        else
            set zx_xd_raw_entries to zx_xd_db
        end
        if length(zx_xd_raw_entries) > MAX_ENTRIES then
            give back {ok: no, path: zx_xd_file, bytes: 0, message: "export database has too many entries"}
        end
        set zx_xd_vi to 0
        for each zx_xd_raw_entry in zx_xd_raw_entries
            if zx_normalize_entry(zx_xd_raw_entry) is nothing then
                give back {ok: no, path: zx_xd_file, bytes: 0, message: "cannot export malformed database entry at index " + to_text(zx_xd_vi)}
            end
            set zx_xd_vi to zx_xd_vi + 1
        end
        set zx_xd_db_norm to zx_normalize_db(zx_xd_db, 0)
        set zx_xd_lines to []
        set zx_xd_total to 0
        for each zx_xd_entry in zx_xd_db_norm.entries
            set zx_xd_line to zx_legacy_escape_path(zx_xd_entry.path) + LEGACY_SEPARATOR + to_text(zx_xd_entry.rank) + LEGACY_SEPARATOR + to_text(zx_xd_entry.last_accessed)
            set zx_xd_added to zx_byte_length(zx_xd_line)
            if length(zx_xd_lines) > 0 then
                set zx_xd_added to zx_xd_added + 1
            end
            if zx_xd_total + zx_xd_added > zx_xd_limit then
                give back {ok: no, path: zx_xd_file, bytes: 0, message: "export is too large"}
            end
            set zx_xd_total to zx_xd_total + zx_xd_added
            set zx_xd_lines to push(zx_xd_lines, zx_xd_line)
        end
        set zx_xd_text to text.join(zx_xd_lines, "\n")
        if zx_byte_length(zx_xd_text) > zx_xd_limit then
            give back {ok: no, path: zx_xd_file, bytes: 0, message: "export is too large"}
        end
        set zx_xd_write to zx_write_text_atomic(zx_xd_file, zx_xd_text, zx_xd_token)
        if zx_xd_write.ok is no then
            give back {ok: no, path: zx_xd_write.path, bytes: 0, message: zx_xd_write.message}
        end
        give back {ok: yes, path: zx_xd_write.path, bytes: zx_byte_length(zx_xd_text), message: ""}
    end

    // ---- Interactive picker ----------------------------------------------
    to zx_picker_copy_cost(zx_pcc_entry)
        if not is_record(zx_pcc_entry) then
            give back 2
        end
        set zx_pcc_path to zx_get(zx_pcc_entry, "path", nothing)
        if not is_text(zx_pcc_path) or zx_pcc_path is "" then
            give back 2
        end
        set zx_pcc_bytes to zx_byte_length(zx_pcc_path)
        if zx_pcc_bytes > MAX_PATH_LENGTH then
            give back 2
        end
        // Charge validation/normalization plus the copied record fields.
        give back 1 + zx_pcc_bytes * 2
    end
    to zx_picker_matches_cost(zx_pmc_entry, zx_pmc_query_bytes, zx_pmc_words)
        if not is_record(zx_pmc_entry) then
            give back 2
        end
        set zx_pmc_path to zx_get(zx_pmc_entry, "path", nothing)
        if not is_text(zx_pmc_path) or zx_pmc_path is "" then
            give back 2
        end
        set zx_pmc_bytes to zx_byte_length(zx_pmc_path)
        if zx_pmc_bytes > MAX_PATH_LENGTH then
            give back 2
        end
        set zx_pmc_wc to 0
        if is_list(zx_pmc_words) then
            set zx_pmc_wc to length(zx_pmc_words)
        end
        set zx_pmc_qb to 0
        if is_number(zx_pmc_query_bytes) then
            if zx_pmc_query_bytes > 0 then
                set zx_pmc_qb to floor(zx_pmc_query_bytes)
            end
        end
        // Lowercasing scans the full path once, and each query word scans it
        // again; query bytes are charged per word by contains matching.
        give back 1 + zx_pmc_bytes * (1 + zx_pmc_wc) + zx_pmc_qb * zx_pmc_wc
    end
    to zx_picker_sort_cost(zx_psc_entries)
        set zx_psc_count to length(zx_psc_entries)
        if zx_psc_count <= 1 then
            if zx_psc_count is 1 then
                set zx_psc_only to zx_psc_entries[0]
                set zx_psc_only_path to zx_get(zx_psc_only, "path", "")
                if is_text(zx_psc_only_path) then
                    give back 8 + zx_byte_length(zx_psc_only_path)
                end
                give back 8
            end
            give back 0
        end
        set zx_psc_factor to 0
        set zx_psc_n to zx_psc_count
        while zx_psc_n > 1
            set zx_psc_n to floor((zx_psc_n + 1) / 2)
            set zx_psc_factor to zx_psc_factor + 1
        end
        if zx_psc_factor < 1 then
            set zx_psc_factor to 1
        end
        set zx_psc_base to 0
        for each zx_psc_entry in zx_psc_entries
            set zx_psc_bytes to 0
            if is_record(zx_psc_entry) then
                set zx_psc_path to zx_get(zx_psc_entry, "path", "")
                if is_text(zx_psc_path) then
                    set zx_psc_bytes to zx_byte_length(zx_psc_path)
                    if zx_psc_bytes > MAX_PATH_LENGTH then
                        set zx_psc_bytes to MAX_PATH_LENGTH
                    end
                end
            end
            set zx_psc_base to zx_psc_base + 8 + zx_psc_bytes
        end
        give back zx_psc_base * zx_psc_factor
    end
    to zx_picker_copy_entry(zx_pce_entry)
        if not is_record(zx_pce_entry) then
            give back nothing
        end
        if not is_text(zx_get(zx_pce_entry, "path", nothing)) then
            give back nothing
        end
        set zx_pce_path to zx_get(zx_pce_entry, "path", "")
        if zx_pce_path is "" then
            give back nothing
        end
        // Programmatic callers must not bypass normalized path invariants.
        set zx_pce_norm to zx_normalize_path(zx_pce_path, {})
        if zx_pce_norm is "" or zx_pce_norm is not zx_pce_path then
            give back nothing
        end
        set zx_pce_rank to zx_int_in_range(zx_get(zx_pce_entry, "rank", 0), 0, MAX_RANK)
        if zx_pce_rank is nothing then
            set zx_pce_rank to 0
        end
        set zx_pce_last to zx_int_in_range(zx_get(zx_pce_entry, "last_accessed", 0), 0, MAX_SAFE_INTEGER)
        if zx_pce_last is nothing then
            set zx_pce_last to 0
        end
        give back {path: zx_pce_path, rank: zx_pce_rank, last_accessed: zx_pce_last}
    end
    to zx_picker_clone_state(zx_pcs_state)
        set zx_pcs_src to zx_record_or(zx_pcs_state)
        // Read-only lists are shared; picker operations replace list fields
        // rather than mutating them, so per-key state clones stay O(1).
        set zx_pcs_entries to zx_list_or(zx_get(zx_pcs_src, "entries", []))
        set zx_pcs_filtered to zx_list_or(zx_get(zx_pcs_src, "filtered", []))
        set zx_pcs_query to zx_text_or(zx_get(zx_pcs_src, "query", ""), "")
        set zx_pcs_cursor to zx_int_in_range(zx_get(zx_pcs_src, "cursor", 0), 0, MAX_ENTRIES)
        if zx_pcs_cursor is nothing then
            set zx_pcs_cursor to 0
        end
        if zx_pcs_cursor > length(zx_pcs_filtered) then
            set zx_pcs_cursor to 0
        end
        set zx_pcs_now to zx_int_in_range(zx_get(zx_pcs_src, "now", 0), 0, MAX_SAFE_INTEGER)
        if zx_pcs_now is nothing then
            set zx_pcs_now to 0
        end
        set zx_pcs_selected to zx_get(zx_pcs_src, "selected", nothing)
        if not is_text(zx_pcs_selected) then
            set zx_pcs_selected to nothing
        end
        set zx_pcs_work to zx_int_in_range(zx_get(zx_pcs_src, "work_remaining", MAX_PICKER_WORK_STEPS), 0, MAX_PICKER_WORK_STEPS)
        if zx_pcs_work is nothing then
            set zx_pcs_work to MAX_PICKER_WORK_STEPS
        end
        give back {entries: zx_pcs_entries, filtered: zx_pcs_filtered, query: zx_pcs_query, cursor: zx_pcs_cursor, now: zx_pcs_now, selected: zx_pcs_selected, done: zx_get(zx_pcs_src, "done", no) is yes, cancelled: zx_get(zx_pcs_src, "cancelled", no) is yes, message: zx_text_or(zx_get(zx_pcs_src, "message", ""), ""), work_remaining: zx_pcs_work}
    end
    to zx_picker_budget_exceeded(zx_pbe_state)
        set zx_pbe_state.filtered to []
        set zx_pbe_state.cursor to 0
        set zx_pbe_state.selected to nothing
        set zx_pbe_state.work_remaining to 0
        set zx_pbe_state.message to "picker work budget exceeded"
        give back zx_pbe_state
    end
    to zx_picker_entry_within_cap(zx_pewc_seen)
        if not is_number(zx_pewc_seen) then
            give back no
        end
        if zx_pewc_seen < 0 then
            give back no
        end
        give back zx_pewc_seen < MAX_ENTRIES
    end
    to zx_picker_refilter(zx_pr_state)
        set zx_pr_state to zx_picker_clone_state(zx_pr_state)
        if zx_query_is_invalid(zx_pr_state.query) is yes then
            set zx_pr_state.filtered to []
            set zx_pr_state.cursor to 0
            set zx_pr_state.selected to nothing
            set zx_pr_state.message to "picker query is invalid"
            give back zx_pr_state
        end
        set zx_pr_budget to zx_pr_state.work_remaining
        if zx_pr_budget <= 0 then
            give back zx_picker_budget_exceeded(zx_pr_state)
        end
        set zx_pr_query_cost to 4 + zx_byte_length(zx_pr_state.query)
        if zx_pr_query_cost > zx_pr_budget then
            give back zx_picker_budget_exceeded(zx_pr_state)
        end
        set zx_pr_budget to zx_pr_budget - zx_pr_query_cost
        set zx_pr_words to zx_query_words(zx_pr_state.query)
        set zx_pr_matched to []
        set zx_pr_seen to 0
        for each zx_pr_entry in zx_pr_state.entries
            if zx_picker_entry_within_cap(zx_pr_seen) is no or zx_pr_budget <= 0 then
                give back zx_picker_budget_exceeded(zx_pr_state)
            end
            set zx_pr_entry_cost to zx_picker_matches_cost(zx_pr_entry, zx_byte_length(zx_pr_state.query), zx_pr_words)
            if zx_pr_entry_cost > zx_pr_budget then
                give back zx_picker_budget_exceeded(zx_pr_state)
            end
            set zx_pr_budget to zx_pr_budget - zx_pr_entry_cost
            set zx_pr_seen to zx_pr_seen + 1
            if is_record(zx_pr_entry) then
                set zx_pr_path to zx_get(zx_pr_entry, "path", nothing)
                if is_text(zx_pr_path) and zx_matches_path(zx_pr_path, zx_pr_words) then
                    set zx_pr_matched to push(zx_pr_matched, zx_pr_entry)
                end
            end
        end
        set zx_pr_sort_cost to zx_picker_sort_cost(zx_pr_matched)
        if zx_pr_sort_cost > zx_pr_budget then
            give back zx_picker_budget_exceeded(zx_pr_state)
        end
        set zx_pr_budget to zx_pr_budget - zx_pr_sort_cost
        set zx_pr_sorted to zx_sort_entries(zx_pr_matched, zx_pr_state.now)
        set zx_pr_filtered to []
        for each zx_pr_entry in zx_pr_sorted
            set zx_pr_copy_cost to zx_picker_copy_cost(zx_pr_entry)
            if zx_pr_copy_cost > zx_pr_budget then
                give back zx_picker_budget_exceeded(zx_pr_state)
            end
            set zx_pr_budget to zx_pr_budget - zx_pr_copy_cost
            set zx_pr_copy to zx_picker_copy_entry(zx_pr_entry)
            if zx_pr_copy is not nothing then
                set zx_pr_filtered to push(zx_pr_filtered, zx_pr_copy)
            end
        end
        set zx_pr_state.filtered to zx_pr_filtered
        set zx_pr_state.cursor to 0
        set zx_pr_state.work_remaining to zx_pr_budget
        if length(zx_pr_filtered) is 0 then
            set zx_pr_state.selected to nothing
        end
        give back zx_pr_state
    end
    to zx_picker_new(zx_pn_entries, zx_pn_query, zx_pn_now)
        set zx_pn_now_i to zx_int_in_range(zx_pn_now, 0, MAX_SAFE_INTEGER)
        if zx_pn_now_i is nothing then
            set zx_pn_now_i to 0
        end
        set zx_pn_query_clean to zx_text_or(zx_pn_query, "")
        set zx_pn_message to ""
        if zx_byte_length(zx_pn_query_clean) > MAX_PICKER_QUERY_LENGTH then
            set zx_pn_query_clean to ""
            set zx_pn_message to "picker query is too long"
        end
        if zx_contains_control_char(zx_pn_query_clean) then
            set zx_pn_query_clean to ""
            set zx_pn_message to "picker query contains control characters"
        end
        set zx_pn_work to MAX_PICKER_WORK_STEPS
        set zx_pn_clean_entries to []
        set zx_pn_seen to 0
        for each zx_pn_entry in zx_list_or(zx_pn_entries)
            if zx_picker_entry_within_cap(zx_pn_seen) is no then
                break
            end
            set zx_pn_copy_cost to zx_picker_copy_cost(zx_pn_entry)
            if zx_pn_copy_cost > zx_pn_work then
                set zx_pn_exhausted to {entries: zx_pn_clean_entries, filtered: [], query: zx_pn_query_clean, cursor: 0, now: zx_pn_now_i, selected: nothing, done: no, cancelled: no, message: "picker work budget exceeded", work_remaining: 0}
                give back zx_pn_exhausted
            end
            set zx_pn_work to zx_pn_work - zx_pn_copy_cost
            set zx_pn_seen to zx_pn_seen + 1
            set zx_pn_copy to zx_picker_copy_entry(zx_pn_entry)
            if zx_pn_copy is not nothing then
                set zx_pn_clean_entries to push(zx_pn_clean_entries, zx_pn_copy)
            end
        end
        set zx_pn_state to {entries: zx_pn_clean_entries, filtered: [], query: zx_pn_query_clean, cursor: 0, now: zx_pn_now_i, selected: nothing, done: no, cancelled: no, message: zx_pn_message, work_remaining: zx_pn_work}
        set zx_pn_state to zx_picker_refilter(zx_pn_state)
        if zx_pn_state.message is "" then
            set zx_pn_state.message to zx_pn_message
        end
        give back zx_pn_state
    end
    to zx_picker_current(zx_pc_state)
        if not is_record(zx_pc_state) then
            give back nothing
        end
        set zx_pc_filtered to zx_list_or(zx_get(zx_pc_state, "filtered", []))
        if length(zx_pc_filtered) is 0 then
            give back nothing
        end
        set zx_pc_cursor to zx_int_in_range(zx_get(zx_pc_state, "cursor", 0), 0, MAX_ENTRIES)
        if zx_pc_cursor is nothing or zx_pc_cursor < 0 or zx_pc_cursor >= length(zx_pc_filtered) then
            give back nothing
        end
        give back zx_picker_copy_entry(zx_pc_filtered[zx_pc_cursor])
    end
    to zx_codepoint_is_combining(zx_cc_cp)
        if zx_cc_cp >= 768 and zx_cc_cp <= 879 then
            give back yes
        end
        if zx_cc_cp >= 6832 and zx_cc_cp <= 6911 then
            give back yes
        end
        if zx_cc_cp >= 7616 and zx_cc_cp <= 7679 then
            give back yes
        end
        if zx_cc_cp >= 8400 and zx_cc_cp <= 8447 then
            give back yes
        end
        if zx_cc_cp >= 65024 and zx_cc_cp <= 65039 then
            give back yes
        end
        if zx_cc_cp >= 65056 and zx_cc_cp <= 65071 then
            give back yes
        end
        if zx_cc_cp >= 118784 and zx_cc_cp <= 119039 then
            give back yes
        end
        if zx_cc_cp >= 917760 and zx_cc_cp <= 917999 then
            give back yes
        end
        if zx_cc_cp is 12441 or zx_cc_cp is 12442 then
            give back yes
        end
        give back no
    end
    to zx_codepoint_is_emoji_modifier(zx_cem_cp)
        if zx_cem_cp >= 127995 and zx_cem_cp <= 127999 then
            give back yes
        end
        give back no
    end
    to zx_codepoint_is_regional_indicator(zx_cri_cp)
        if zx_cri_cp >= 127462 and zx_cri_cp <= 127487 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_tag(zx_git_cp)
        if zx_git_cp >= 917536 and zx_git_cp <= 917631 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_indic_linker(zx_gil_cp)
        if zx_gil_cp is 2381 or zx_gil_cp is 2509 or zx_gil_cp is 2637 or zx_gil_cp is 2765 or zx_gil_cp is 2893 or zx_gil_cp is 3021 or zx_gil_cp is 3149 or zx_gil_cp is 3277 or zx_gil_cp is 3405 or zx_gil_cp is 3530 or zx_gil_cp is 4153 or zx_gil_cp is 6098 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_extend(zx_gie_cp)
        if zx_codepoint_is_combining(zx_gie_cp) is yes then
            give back yes
        end
        if zx_codepoint_is_emoji_modifier(zx_gie_cp) is yes then
            give back yes
        end
        if zx_grapheme_is_tag(zx_gie_cp) is yes then
            give back yes
        end
        // U+20E3 COMBINING ENCLOSING KEYCAP and Indic virama linkers.
        if zx_gie_cp is 8419 then
            give back yes
        end
        if zx_grapheme_is_indic_linker(zx_gie_cp) is yes then
            give back yes
        end
        // Common Indic combining vowel signs and marks (Devanagari onward)
        // are grapheme-extend characters too.
        if zx_gie_cp >= 2304 and zx_gie_cp <= 2307 then
            give back yes
        end
        if zx_gie_cp >= 2362 and zx_gie_cp <= 2391 then
            give back yes
        end
        if zx_gie_cp >= 2402 and zx_gie_cp <= 2403 then
            give back yes
        end
        if zx_gie_cp >= 2432 and zx_gie_cp <= 2435 then
            give back yes
        end
        if zx_gie_cp >= 2492 and zx_gie_cp <= 2509 then
            give back yes
        end
        if zx_gie_cp >= 2560 and zx_gie_cp <= 2563 then
            give back yes
        end
        if zx_gie_cp >= 2620 and zx_gie_cp <= 2637 then
            give back yes
        end
        if zx_gie_cp >= 2688 and zx_gie_cp <= 2691 then
            give back yes
        end
        if zx_gie_cp >= 2748 and zx_gie_cp <= 2765 then
            give back yes
        end
        if zx_gie_cp >= 2816 and zx_gie_cp <= 2819 then
            give back yes
        end
        if zx_gie_cp >= 2876 and zx_gie_cp <= 2893 then
            give back yes
        end
        if zx_gie_cp >= 2944 and zx_gie_cp <= 2947 then
            give back yes
        end
        if zx_gie_cp >= 3005 and zx_gie_cp <= 3021 then
            give back yes
        end
        if zx_gie_cp >= 3072 and zx_gie_cp <= 3075 then
            give back yes
        end
        if zx_gie_cp >= 3133 and zx_gie_cp <= 3149 then
            give back yes
        end
        if zx_gie_cp >= 3200 and zx_gie_cp <= 3203 then
            give back yes
        end
        if zx_gie_cp >= 3261 and zx_gie_cp <= 3277 then
            give back yes
        end
        if zx_gie_cp >= 3328 and zx_gie_cp <= 3331 then
            give back yes
        end
        if zx_gie_cp >= 3389 and zx_gie_cp <= 3405 then
            give back yes
        end
        if zx_gie_cp >= 3456 and zx_gie_cp <= 3459 then
            give back yes
        end
        give back no
    end
    to zx_codepoint_is_extended_pictographic(zx_gep_cp)
        if zx_gep_cp >= 126976 and zx_gep_cp <= 129791 then
            give back yes
        end
        if zx_gep_cp >= 9728 and zx_gep_cp <= 10175 then
            give back yes
        end
        if zx_gep_cp >= 8592 and zx_gep_cp <= 10175 then
            give back yes
        end
        if zx_gep_cp >= 11013 and zx_gep_cp <= 11015 then
            give back yes
        end
        if zx_gep_cp is 169 or zx_gep_cp is 174 or zx_gep_cp is 8252 or zx_gep_cp is 8265 or zx_gep_cp is 8482 or zx_gep_cp is 8505 or zx_gep_cp is 11035 or zx_gep_cp is 11036 or zx_gep_cp is 12336 or zx_gep_cp is 12349 or zx_gep_cp is 12350 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_control(zx_gic_cp)
        if zx_gic_cp < 32 or (zx_gic_cp >= 127 and zx_gic_cp <= 159) then
            give back yes
        end
        if zx_gic_cp is 8232 or zx_gic_cp is 8233 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_hangul_l(zx_ghl_cp)
        if zx_ghl_cp >= 4352 and zx_ghl_cp <= 4447 then
            give back yes
        end
        if zx_ghl_cp >= 43360 and zx_ghl_cp <= 43388 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_hangul_v(zx_ghv_cp)
        if zx_ghv_cp >= 4448 and zx_ghv_cp <= 4519 then
            give back yes
        end
        if zx_ghv_cp >= 55216 and zx_ghv_cp <= 55238 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_hangul_t(zx_ght_cp)
        if zx_ght_cp >= 4520 and zx_ght_cp <= 4607 then
            give back yes
        end
        if zx_ght_cp >= 55243 and zx_ght_cp <= 55291 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_hangul_syllable(zx_ghs_cp)
        if zx_ghs_cp >= 44032 and zx_ghs_cp <= 55203 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_hangul_lv(zx_ghv_cp)
        if zx_grapheme_is_hangul_syllable(zx_ghv_cp) is yes and (zx_ghv_cp - 44032) % 28 is 0 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_is_hangul_lvt(zx_ghv_cp)
        if zx_grapheme_is_hangul_syllable(zx_ghv_cp) is yes and (zx_ghv_cp - 44032) % 28 is not 0 then
            give back yes
        end
        give back no
    end
    to zx_grapheme_hangul_no_break(zx_ghn_prev, zx_ghn_cur)
        if zx_grapheme_is_hangul_l(zx_ghn_prev) is yes then
            if zx_grapheme_is_hangul_l(zx_ghn_cur) is yes or zx_grapheme_is_hangul_v(zx_ghn_cur) is yes or zx_grapheme_is_hangul_lv(zx_ghn_cur) is yes or zx_grapheme_is_hangul_lvt(zx_ghn_cur) is yes then
                give back yes
            end
        end
        if zx_grapheme_is_hangul_lv(zx_ghn_prev) is yes or zx_grapheme_is_hangul_v(zx_ghn_prev) is yes then
            if zx_grapheme_is_hangul_v(zx_ghn_cur) is yes or zx_grapheme_is_hangul_t(zx_ghn_cur) is yes then
                give back yes
            end
        end
        if zx_grapheme_is_hangul_lvt(zx_ghn_prev) is yes or zx_grapheme_is_hangul_t(zx_ghn_prev) is yes then
            if zx_grapheme_is_hangul_t(zx_ghn_cur) is yes then
                give back yes
            end
        end
        give back no
    end
    to zx_grapheme_is_indic_consonant(zx_gic_cp)
        if zx_gic_cp >= 2325 and zx_gic_cp <= 2361 then
            give back yes
        end
        if zx_gic_cp >= 2392 and zx_gic_cp <= 2399 then
            give back yes
        end
        if zx_gic_cp >= 2453 and zx_gic_cp <= 2489 then
            give back yes
        end
        if zx_gic_cp >= 2524 and zx_gic_cp <= 2527 then
            give back yes
        end
        if zx_gic_cp >= 2581 and zx_gic_cp <= 2617 then
            give back yes
        end
        if zx_gic_cp >= 2649 and zx_gic_cp <= 2654 then
            give back yes
        end
        if zx_gic_cp >= 2709 and zx_gic_cp <= 2745 then
            give back yes
        end
        if zx_gic_cp >= 2837 and zx_gic_cp <= 2873 then
            give back yes
        end
        if zx_gic_cp >= 2965 and zx_gic_cp <= 3001 then
            give back yes
        end
        if zx_gic_cp >= 3093 and zx_gic_cp <= 3129 then
            give back yes
        end
        if zx_gic_cp >= 3221 and zx_gic_cp <= 3257 then
            give back yes
        end
        if zx_gic_cp >= 3349 and zx_gic_cp <= 3386 then
            give back yes
        end
        if zx_gic_cp >= 3482 and zx_gic_cp <= 3526 then
            give back yes
        end
        give back no
    end
    to zx_prev_grapheme_index(zx_pgi_text)
        if not is_text(zx_pgi_text) or zx_pgi_text is "" then
            give back 0
        end
        set zx_pgi_start to length(zx_pgi_text) - 1
        while zx_pgi_start > 0
            set zx_pgi_cp to zx_utf8_codepoint(zx_char_at(zx_pgi_text, zx_pgi_start))
            set zx_pgi_prev_cp to zx_utf8_codepoint(zx_char_at(zx_pgi_text, zx_pgi_start - 1))
            set zx_pgi_join to no
            if zx_pgi_cp is 10 and zx_pgi_prev_cp is 13 then
                set zx_pgi_join to yes
            else if zx_pgi_cp is 8205 or zx_grapheme_is_extend(zx_pgi_cp) is yes then
                // GB9: x Extend and x ZWJ, including VS16, keycaps, skin
                // tone modifiers, and emoji tag sequences.
                set zx_pgi_join to yes
            else if zx_grapheme_is_control(zx_pgi_cp) is yes or zx_grapheme_is_control(zx_pgi_prev_cp) is yes then
                set zx_pgi_join to no
            else if zx_pgi_prev_cp is 8205 then
                // GB11: Extended_Pictographic Extend* ZWJ x Extended_Pictographic
                if zx_codepoint_is_extended_pictographic(zx_pgi_cp) is yes then
                    set zx_pgi_j to zx_pgi_start - 2
                    set zx_pgi_ep_found to no
                    while zx_pgi_j >= 0
                        set zx_pgi_scan to zx_utf8_codepoint(zx_char_at(zx_pgi_text, zx_pgi_j))
                        if zx_grapheme_is_extend(zx_pgi_scan) is yes then
                            set zx_pgi_j to zx_pgi_j - 1
                        else
                            if zx_codepoint_is_extended_pictographic(zx_pgi_scan) is yes then
                                set zx_pgi_ep_found to yes
                            end
                            break
                        end
                    end
                    if zx_pgi_ep_found is yes then
                        set zx_pgi_join to yes
                    end
                end
            else if zx_codepoint_is_regional_indicator(zx_pgi_cp) is yes and zx_codepoint_is_regional_indicator(zx_pgi_prev_cp) is yes then
                // GB12/GB13: pair regional indicators from the run start.
                set zx_pgi_j to zx_pgi_start - 1
                set zx_pgi_ri_count to 0
                while zx_pgi_j >= 0
                    set zx_pgi_scan to zx_utf8_codepoint(zx_char_at(zx_pgi_text, zx_pgi_j))
                    if zx_codepoint_is_regional_indicator(zx_pgi_scan) is yes then
                        set zx_pgi_ri_count to zx_pgi_ri_count + 1
                        set zx_pgi_j to zx_pgi_j - 1
                    else
                        break
                    end
                end
                if zx_pgi_ri_count % 2 is 1 then
                    set zx_pgi_join to yes
                end
            else if zx_grapheme_hangul_no_break(zx_pgi_prev_cp, zx_pgi_cp) is yes then
                set zx_pgi_join to yes
            else if zx_grapheme_is_indic_consonant(zx_pgi_cp) is yes then
                // GB9c: consonant (extend|linker)* linker (extend|linker)* x consonant.
                set zx_pgi_j to zx_pgi_start - 1
                set zx_pgi_linker_seen to no
                set zx_pgi_base_found to no
                while zx_pgi_j >= 0
                    set zx_pgi_scan to zx_utf8_codepoint(zx_char_at(zx_pgi_text, zx_pgi_j))
                    if zx_grapheme_is_indic_linker(zx_pgi_scan) is yes then
                        set zx_pgi_linker_seen to yes
                        set zx_pgi_j to zx_pgi_j - 1
                    else if zx_grapheme_is_extend(zx_pgi_scan) is yes or zx_pgi_scan is 8205 then
                        set zx_pgi_j to zx_pgi_j - 1
                    else
                        if zx_grapheme_is_indic_consonant(zx_pgi_scan) is yes then
                            set zx_pgi_base_found to yes
                        end
                        break
                    end
                end
                if zx_pgi_linker_seen is yes and zx_pgi_base_found is yes then
                    set zx_pgi_join to yes
                end
            end
            if zx_pgi_join is yes then
                set zx_pgi_start to zx_pgi_start - 1
            else
                break
            end
        end
        give back zx_pgi_start
    end
    to zx_picker_apply(zx_pa_state, zx_pa_key)
        set zx_pa_state to zx_picker_clone_state(zx_pa_state)
        if zx_pa_state.done is yes or zx_pa_state.cancelled is yes then
            give back zx_pa_state
        end
        if zx_pa_state.work_remaining <= 0 then
            set zx_pa_state.message to "picker work budget exceeded"
            give back zx_pa_state
        end
        if not is_text(zx_pa_key) then
            set zx_pa_state.message to "invalid picker input"
            give back zx_pa_state
        end
        if zx_byte_length(zx_pa_key) > MAX_PICKER_KEY_LENGTH then
            set zx_pa_state.message to "picker input is too long"
            give back zx_pa_state
        end
        // Handle raw control characters without polluting the filter query.
        if zx_contains_control_char(zx_pa_key) then
            set zx_pa_cp to zx_utf8_codepoint(zx_char_at(zx_pa_key, 0))
            if zx_pa_cp is 27 or zx_pa_cp is 3 or zx_pa_cp is 4 then
                set zx_pa_state.cancelled to yes
                set zx_pa_state.message to "selection cancelled"
                give back zx_pa_state
            end
            if zx_pa_cp is 8 or zx_pa_cp is 127 then
                if length(zx_pa_state.query) > 0 then
                    set zx_pa_cut to zx_prev_grapheme_index(zx_pa_state.query)
                    set zx_pa_state.query to text.slice(zx_pa_state.query, 0, zx_pa_cut)
                end
                set zx_pa_state.message to ""
                give back zx_picker_refilter(zx_pa_state)
            end
            if zx_pa_cp is 21 then
                set zx_pa_state.query to ""
                set zx_pa_state.message to ""
                give back zx_picker_refilter(zx_pa_state)
            end
            if zx_pa_cp is 10 or zx_pa_cp is 13 then
                // Normalize raw line endings to the textual enter key without
                // recursing into this module function (module functions cannot
                // call themselves or forward-defined functions).
                set zx_pa_key to "enter"
            else
                set zx_pa_state.message to "unsupported control key"
                give back zx_pa_state
            end
        end
        set zx_pa_trimmed to text.trim(zx_pa_key)
        set zx_pa_name to text.lowercase(zx_pa_trimmed)
        if zx_pa_key is "" then
            set zx_pa_state.cancelled to yes
            set zx_pa_state.message to "selection cancelled"
            give back zx_pa_state
        end
        if zx_pa_name is "enter" or zx_pa_name is "return" or zx_pa_name is "accept" or zx_pa_name is "tab" then
            set zx_pa_current to zx_picker_current(zx_pa_state)
            if zx_pa_current is nothing then
                set zx_pa_state.message to "no matching directory"
            else
                set zx_pa_state.selected to zx_pa_current.path
                set zx_pa_state.done to yes
                set zx_pa_state.message to ""
            end
            give back zx_pa_state
        end
        if zx_pa_trimmed is "esc" or zx_pa_name is "esc" or zx_pa_name is "escape" or zx_pa_name is "ctrl-c" or zx_pa_name is "abort" or zx_pa_name is "cancel" then
            set zx_pa_state.cancelled to yes
            set zx_pa_state.message to "selection cancelled"
            give back zx_pa_state
        end
        // Named navigation keys are case-insensitive; single-letter nav keys
        // are lowercase only so uppercase J/K/G can be typed into the query.
        if zx_pa_trimmed is "j" or zx_pa_name is "down" or zx_pa_name is "ctrl-n" then
            if zx_pa_state.cursor + 1 < length(zx_pa_state.filtered) then
                set zx_pa_state.cursor to zx_pa_state.cursor + 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_trimmed is "k" or zx_pa_name is "up" or zx_pa_name is "ctrl-p" then
            if zx_pa_state.cursor > 0 then
                set zx_pa_state.cursor to zx_pa_state.cursor - 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_trimmed is "g" or zx_pa_name is "home" then
            set zx_pa_state.cursor to 0
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_name is "end" then
            if length(zx_pa_state.filtered) > 0 then
                set zx_pa_state.cursor to length(zx_pa_state.filtered) - 1
            end
            set zx_pa_state.message to ""
            give back zx_pa_state
        end
        if zx_pa_name is "backspace" or zx_pa_name is "ctrl-h" then
            if length(zx_pa_state.query) > 0 then
                set zx_pa_cut to zx_prev_grapheme_index(zx_pa_state.query)
                set zx_pa_state.query to text.slice(zx_pa_state.query, 0, zx_pa_cut)
            end
            set zx_pa_state.message to ""
            give back zx_picker_refilter(zx_pa_state)
        end
        if zx_pa_name is "ctrl-u" or zx_pa_name is "clear" then
            set zx_pa_state.query to ""
            set zx_pa_state.message to ""
            give back zx_picker_refilter(zx_pa_state)
        end
        if zx_byte_length(zx_pa_state.query) + zx_byte_length(zx_pa_key) > MAX_PICKER_QUERY_LENGTH then
            set zx_pa_state.message to "picker query is too long"
            give back zx_pa_state
        end
        set zx_pa_state.query to zx_pa_state.query + zx_pa_key
        set zx_pa_state.message to ""
        give back zx_picker_refilter(zx_pa_state)
    end
    to zx_picker_apply_keys(zx_pk_state, zx_pk_keys)
        set zx_pk_out to zx_picker_clone_state(zx_pk_state)
        if not is_list(zx_pk_keys) then
            set zx_pk_out.message to "picker keys must be a list"
            give back zx_pk_out
        end
        set zx_pk_count to 0
        for each zx_pk_key in zx_pk_keys
            if zx_pk_count >= MAX_PICKER_KEYS then
                set zx_pk_out.message to "too many picker keys"
                break
            end
            if zx_get(zx_pk_out, "work_remaining", MAX_PICKER_WORK_STEPS) <= 0 then
                break
            end
            if zx_pk_out.done is no and zx_pk_out.cancelled is no then
                set zx_pk_out to zx_picker_apply(zx_pk_out, zx_pk_key)
            end
            set zx_pk_count to zx_pk_count + 1
        end
        give back zx_pk_out
    end
    to zx_interactive_select(zx_is_db, zx_is_query, zx_is_keys, zx_is_now, zx_is_options)
        set zx_is_opts to zx_record_or(zx_is_options)
        set zx_is_patterns to zx_list_or(zx_get(zx_is_opts, "exclusions", []))
        set zx_is_budget to zx_work_budget_new(MAX_EXCLUSION_BUDGET_STEPS, MAX_EXCLUSION_BUDGET_BYTES)
        set zx_is_prep_res to zx_prepare_exclusions_budget(zx_is_patterns, zx_is_budget)
        set zx_is_budget to zx_is_prep_res.budget
        set zx_is_prepared to zx_is_prep_res.prepared
        set zx_is_raw_entries to zx_list_or(zx_get(zx_is_db, "entries", []))
        set zx_is_raw_count to length(zx_is_raw_entries)
        if zx_is_raw_count > MAX_ENTRIES then
            set zx_is_raw_count to MAX_ENTRIES
        end
        if length(zx_is_prepared) > 0 and zx_is_raw_count * length(zx_is_prepared) > MAX_EXCLUSION_PAIRS then
            set zx_is_entries to []
            set zx_is_state to zx_picker_new([], zx_is_query, zx_is_now)
            set zx_is_state.message to "exclusion work budget exceeded"
            give back {ok: no, selected: nothing, cancelled: no, query: zx_is_state.query, matches: [], state: zx_is_state, message: zx_is_state.message}
        end
        set zx_is_entries to []
        if is_record(zx_is_db) then
            set zx_is_count to 0
            for each zx_is_raw in zx_is_raw_entries
                if zx_is_count >= MAX_ENTRIES or zx_get(zx_is_budget, "exhausted", no) is yes then
                    break
                end
                set zx_is_entry to zx_normalize_entry(zx_is_raw)
                if zx_is_entry is not nothing then
                    set zx_is_count to zx_is_count + 1
                    set zx_is_ex_res to zx_excluded_prepared_budget(zx_is_entry.path, zx_is_prepared, zx_is_budget)
                    set zx_is_budget to zx_is_ex_res.budget
                    if zx_is_ex_res.excluded is no then
                        set zx_is_entries to push(zx_is_entries, zx_is_entry)
                    end
                end
            end
        end
        if zx_get(zx_is_budget, "exhausted", no) is yes then
            set zx_is_state to zx_picker_new([], zx_is_query, zx_is_now)
            set zx_is_state.message to "exclusion work budget exceeded"
            give back {ok: no, selected: nothing, cancelled: no, query: zx_is_state.query, matches: [], state: zx_is_state, message: zx_is_state.message}
        end
        set zx_is_state to zx_picker_new(zx_is_entries, zx_is_query, zx_is_now)
        if is_list(zx_is_keys) then
            set zx_is_state to zx_picker_apply_keys(zx_is_state, zx_is_keys)
        end
        set zx_is_pick to -1
        set zx_is_pick_raw to zx_get(zx_is_opts, "pick_index", nothing)
        if zx_is_pick_raw is not nothing then
            set zx_is_pick_i to zx_int_in_range(zx_is_pick_raw, 0, MAX_ENTRIES)
            if zx_is_pick_i is nothing then
                set zx_is_state.message to "invalid selection index"
                set zx_is_state.cancelled to yes
                give back {ok: no, selected: nothing, cancelled: yes, query: zx_is_state.query, matches: zx_is_state.filtered, state: zx_is_state, message: zx_is_state.message}
            end
            set zx_is_pick to zx_is_pick_i
        end
        if zx_is_pick >= 0 and zx_is_state.done is no and zx_is_state.cancelled is no then
            if zx_is_pick < length(zx_is_state.filtered) then
                set zx_is_state.selected to zx_is_state.filtered[zx_is_pick].path
                set zx_is_state.done to yes
            else
                set zx_is_state.message to "selection index is out of range"
            end
        end
        set zx_is_ok to zx_is_state.selected is not nothing
        if zx_is_state.cancelled is yes then
            set zx_is_ok to no
        end
        give back {ok: zx_is_ok, selected: zx_is_state.selected, cancelled: zx_is_state.cancelled, query: zx_is_state.query, matches: zx_is_state.filtered, state: zx_is_state, message: zx_is_state.message}
    end
    to zx_picker_line_step(zx_lls_state, zx_lls_line, zx_lls_eof)
        set zx_lls_out to zx_picker_clone_state(zx_lls_state)
        if zx_lls_eof is yes then
            set zx_lls_out.cancelled to yes
            set zx_lls_out.message to "input closed"
            give back zx_lls_out
        end
        if not is_text(zx_lls_line) then
            set zx_lls_out.message to "invalid line input"
            give back zx_lls_out
        end
        if zx_byte_length(zx_lls_line) > MAX_PICKER_KEY_LENGTH then
            set zx_lls_out.message to "picker input is too long"
            give back zx_lls_out
        end
        set zx_lls_trimmed to text.trim(zx_lls_line)
        set zx_lls_lower to text.lowercase(zx_lls_trimmed)
        if zx_lls_trimmed is "" or zx_lls_lower is "enter" or zx_lls_lower is "return" then
            // Blank line / Enter accepts the currently highlighted match.
            give back zx_picker_apply(zx_lls_out, "enter")
        end
        if zx_lls_lower is "esc" or zx_lls_lower is "escape" or zx_lls_lower is "cancel" or zx_lls_lower is "/cancel" or zx_lls_lower is "ctrl-c" then
            set zx_lls_out.cancelled to yes
            set zx_lls_out.message to "selection cancelled"
            give back zx_lls_out
        end
        if zx_lls_lower is "up" or zx_lls_lower is "down" or zx_lls_lower is "home" or zx_lls_lower is "end" or zx_lls_lower is "backspace" or zx_lls_lower is "ctrl-u" or zx_lls_lower is "clear" then
            give back zx_picker_apply(zx_lls_out, zx_lls_lower)
        end
        if text.starts_with(zx_lls_line, bytes.text([27])) then
            set zx_lls_out.cancelled to yes
            set zx_lls_out.message to "selection cancelled"
            give back zx_lls_out
        end
        if zx_contains_control_char(zx_lls_line) then
            set zx_lls_out.message to "unsupported control input"
            give back zx_lls_out
        end
        if zx_byte_length(zx_lls_out.query) + zx_byte_length(zx_lls_line) > MAX_PICKER_QUERY_LENGTH then
            set zx_lls_out.message to "picker query is too long"
            give back zx_lls_out
        end
        set zx_lls_out.query to zx_lls_out.query + zx_lls_line
        set zx_lls_out.message to ""
        give back zx_picker_refilter(zx_lls_out)
    end
    to zx_picker_line_mode(zx_lm_state)
        set zx_lm_state to zx_picker_clone_state(zx_lm_state)
        console.error("Select a directory (type to filter, blank/enter accepts, esc/cancel cancels):")
        set zx_lm_i to 0
        while zx_lm_i < length(zx_lm_state.filtered) and zx_lm_i < 30
            set zx_lm_entry to zx_lm_state.filtered[zx_lm_i]
            set zx_lm_marker to "  "
            if zx_lm_i is zx_lm_state.cursor then
                set zx_lm_marker to "> "
            end
            console.error(zx_sanitize_message(zx_lm_marker + to_text(zx_lm_i + 1) + " " + zx_lm_entry.path))
            set zx_lm_i to zx_lm_i + 1
        end
        set zx_lm_inputs to 0
        set zx_lm_bytes to 0
        set zx_lm_handle to nothing
        try
            set zx_lm_handle to files.open_lines("/dev/stdin")
        catch zx_lm_open_error
            set zx_lm_handle to nothing
        end
        while zx_lm_state.done is no and zx_lm_state.cancelled is no and zx_lm_inputs < MAX_LINE_MODE_INPUTS
            set zx_lm_line to ""
            set zx_lm_eof to no
            if zx_lm_handle is nothing then
                set zx_lm_eof to yes
            else
                try
                    set zx_lm_raw_line to files.next_line(zx_lm_handle)
                    if zx_lm_raw_line is nothing then
                        set zx_lm_eof to yes
                    else if is_text(zx_lm_raw_line) then
                        set zx_lm_line to zx_lm_raw_line
                        if text.ends_with(zx_lm_line, CR_TEXT) then
                            set zx_lm_line to text.slice(zx_lm_line, 0, length(zx_lm_line) - 1)
                        end
                    else
                        set zx_lm_eof to yes
                    end
                catch zx_lm_error
                    set zx_lm_eof to yes
                end
            end
            if zx_lm_eof is no then
                set zx_lm_line_bytes to zx_byte_length(zx_lm_line)
                if zx_lm_line_bytes > MAX_LINE_MODE_BYTES or zx_lm_line_bytes > MAX_STREAM_LINE_BYTES then
                    set zx_lm_state.cancelled to yes
                    set zx_lm_state.message to "picker input is too large"
                    break
                end
                set zx_lm_bytes to zx_lm_bytes + zx_lm_line_bytes + 1
                if zx_lm_bytes > MAX_LINE_MODE_BYTES then
                    set zx_lm_state.cancelled to yes
                    set zx_lm_state.message to "picker input is too large"
                    break
                end
            end
            set zx_lm_state to zx_picker_line_step(zx_lm_state, zx_lm_line, zx_lm_eof)
            set zx_lm_inputs to zx_lm_inputs + 1
            if zx_lm_state.done is no and zx_lm_state.cancelled is no then
                console.error(zx_sanitize_message("query: " + zx_lm_state.query + " (" + to_text(length(zx_lm_state.filtered)) + " matches)"))
            end
        end
        if zx_lm_handle is not nothing then
            try
                files.close(zx_lm_handle)
            catch zx_lm_close_error
            end
        end
        if zx_lm_state.done is no and zx_lm_state.cancelled is no then
            set zx_lm_state.cancelled to yes
            set zx_lm_state.message to "too many picker inputs"
        end
        give back zx_lm_state
    end

    // ---- Shell integration ------------------------------------------------
    to zx_normalize_shell(zx_ns_value)
        set zx_ns_clean to text.lowercase(text.trim(zx_text_or(zx_ns_value, "")))
        if zx_ns_clean is "sh" then
            set zx_ns_clean to SHELL_BASH
        end
        if zx_ns_clean is "auto" then
            set zx_ns_clean to SHELL_BASH
        end
        if zx_ns_clean is SHELL_BASH or zx_ns_clean is SHELL_ZSH or zx_ns_clean is SHELL_FISH then
            give back zx_ns_clean
        end
        give back ""
    end
    to zx_safe_hook_command(zx_hc_value)
        if not is_text(zx_hc_value) then
            give back ""
        end
        if zx_byte_length(zx_hc_value) is 0 or zx_byte_length(zx_hc_value) > 256 then
            give back ""
        end
        if text.starts_with(zx_hc_value, "-") then
            give back ""
        end
        if zx_text_has_control(zx_hc_value) then
            give back ""
        end
        try
            if regex.is_match(zx_hc_value, "^[A-Za-z0-9_./+-]+$") is no then
                give back ""
            end
        catch zx_hc_problem
            give back ""
        end
        give back zx_hc_value
    end
    to zx_hook_exclude_args(zx_he_patterns, zx_he_shell)
        set zx_he_args to ""
        if is_list(zx_he_patterns) then
            set zx_he_count to 0
            for each zx_he_pattern in zx_he_patterns
                if zx_he_count >= MAX_EXCLUDE_PATTERNS then
                    break
                end
                if is_text(zx_he_pattern) then
                    if zx_byte_length(zx_he_pattern) <= MAX_EXCLUDE_PATTERN and zx_text_has_control(zx_he_pattern) is no then
                        set zx_he_args to zx_he_args + " --exclude " + zx_shell_quote(zx_he_pattern, zx_he_shell)
                        set zx_he_count to zx_he_count + 1
                    end
                end
            end
        end
        give back zx_he_args
    end
    to zx_build_shell_hook(zx_bh_shell, zx_bh_options)
        set zx_bh_opts to zx_record_or(zx_bh_options)
        set zx_bh_shell_in to zx_text_or(zx_bh_shell, "")
        set zx_bh_shell to zx_normalize_shell(zx_bh_shell)
        if zx_bh_shell is "" then
            give back {ok: no, shell: zx_bh_shell_in, script: "", message: "unsupported shell; choose bash, zsh or fish"}
        end
        set zx_bh_command_raw to zx_get(zx_bh_opts, "command", DEFAULT_HOOK_COMMAND)
        if zx_bh_command_raw is nothing then
            set zx_bh_command_raw to DEFAULT_HOOK_COMMAND
        end
        if not is_text(zx_bh_command_raw) then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook command must be text"}
        end
        set zx_bh_command to zx_safe_hook_command(text.trim(zx_bh_command_raw))
        if zx_bh_command is "" then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook command contains unsafe characters"}
        end
        set zx_bh_db_raw to zx_get(zx_bh_opts, "db", nothing)
        if zx_bh_db_raw is nothing then
            set zx_bh_db_raw to zx_get(zx_bh_opts, "db_path", nothing)
        end
        set zx_bh_db to ""
        if is_text(zx_bh_db_raw) and zx_bh_db_raw is not "" then
            set zx_bh_db_target to zx_resolve_target_path(zx_bh_db_raw)
            if zx_bh_db_target.ok is no then
                give back {ok: no, shell: zx_bh_shell, script: "", message: "invalid hook database path: " + zx_bh_db_target.message}
            end
            set zx_bh_db to zx_bh_db_target.path
        else if zx_bh_db_raw is not nothing and zx_bh_db_raw is not "" then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook database path must be text"}
        else
            set zx_bh_db to zx_default_db_path()
        end
        if zx_bh_db is "" or text.starts_with(zx_bh_db, "/") is no then
            give back {ok: no, shell: zx_bh_shell, script: "", message: "hook database path must be absolute"}
        end
        set zx_bh_prefix to "command " + zx_shell_quote(zx_bh_command, zx_bh_shell) + " --db " + zx_shell_quote(zx_bh_db, zx_bh_shell)
        set zx_bh_patterns to zx_list_or(zx_get(zx_bh_opts, "exclusions", zx_get(zx_bh_opts, "exclude", [])))
        set zx_bh_args to zx_hook_exclude_args(zx_bh_patterns, zx_bh_shell)
        set zx_bh_lines to []
        if zx_bh_shell is SHELL_BASH then
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for bash")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.bashrc and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "__zoxide_hook() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local ret=@@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    " + zx_bh_prefix + " add" + zx_bh_args + " -- \"@@ZXDOLLAR@@@@ZXLBRACE@@PWD@@ZXRBRACE@@\" >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "    return @@ZXDOLLAR@@ret")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "case \":@@ZXDOLLAR@@@@ZXLBRACE@@PROMPT_COMMAND:-@@ZXRBRACE@@:\" in")
            set zx_bh_lines to push(zx_bh_lines, "    *\":__zoxide_hook:\"*) ;;")
            set zx_bh_lines to push(zx_bh_lines, "    *) PROMPT_COMMAND=\"__zoxide_hook@@ZXDOLLAR@@@@ZXLBRACE@@PROMPT_COMMAND:+;@@ZXDOLLAR@@PROMPT_COMMAND@@ZXRBRACE@@\" ;;")
            set zx_bh_lines to push(zx_bh_lines, "esac")
            set zx_bh_lines to push(zx_bh_lines, "z() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " query -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- \"@@ZXDOLLAR@@result\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "zi() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " zi -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    [ -n \"@@ZXDOLLAR@@result\" ] && cd -- \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
        else if zx_bh_shell is SHELL_ZSH then
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for zsh")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.zshrc and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "__zoxide_hook() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local ret=@@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    " + zx_bh_prefix + " add" + zx_bh_args + " -- \"@@ZXDOLLAR@@@@ZXLBRACE@@PWD@@ZXRBRACE@@\" >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "    return @@ZXDOLLAR@@ret")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "autoload -Uz add-zsh-hook")
            set zx_bh_lines to push(zx_bh_lines, "add-zsh-hook precmd __zoxide_hook")
            set zx_bh_lines to push(zx_bh_lines, "z() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " query -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- \"@@ZXDOLLAR@@result\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "zi() @@ZXLBRACE@@")
            set zx_bh_lines to push(zx_bh_lines, "    local result")
            set zx_bh_lines to push(zx_bh_lines, "    result=\"@@ZXDOLLAR@@(" + zx_bh_prefix + " zi -- \"@@ZXDOLLAR@@@\")\" || return @@ZXDOLLAR@@?")
            set zx_bh_lines to push(zx_bh_lines, "    [[ -n \"@@ZXDOLLAR@@result\" ]] && cd -- \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "@@ZXRBRACE@@")
        else
            set zx_bh_lines to push(zx_bh_lines, "# app-zoxide shell integration for fish")
            set zx_bh_lines to push(zx_bh_lines, "# Add this to ~/.config/fish/config.fish and restart the shell.")
            set zx_bh_lines to push(zx_bh_lines, "function __zoxide_hook --on-event fish_prompt")
            set zx_bh_lines to push(zx_bh_lines, "    " + zx_bh_prefix + " add" + zx_bh_args + " -- @@ZXDOLLAR@@PWD >/dev/null 2>&1")
            set zx_bh_lines to push(zx_bh_lines, "end")
            set zx_bh_lines to push(zx_bh_lines, "function z")
            set zx_bh_lines to push(zx_bh_lines, "    set -l result (" + zx_bh_prefix + " query -- @@ZXDOLLAR@@argv)")
            set zx_bh_lines to push(zx_bh_lines, "    or return @@ZXDOLLAR@@status")
            set zx_bh_lines to push(zx_bh_lines, "    cd -- @@ZXDOLLAR@@result")
            set zx_bh_lines to push(zx_bh_lines, "end")
            set zx_bh_lines to push(zx_bh_lines, "function zi")
            set zx_bh_lines to push(zx_bh_lines, "    set -l result (" + zx_bh_prefix + " zi -- @@ZXDOLLAR@@argv)")
            set zx_bh_lines to push(zx_bh_lines, "    or return @@ZXDOLLAR@@status")
            set zx_bh_lines to push(zx_bh_lines, "    if test -n \"@@ZXDOLLAR@@result\"")
            set zx_bh_lines to push(zx_bh_lines, "        cd -- @@ZXDOLLAR@@result")
            set zx_bh_lines to push(zx_bh_lines, "    end")
            set zx_bh_lines to push(zx_bh_lines, "end")
        end
        set zx_bh_script to text.replace(text.join(zx_bh_lines, "\n"), DOLLAR_MARKER, bytes.text([36]))
        set zx_bh_script to text.replace(zx_bh_script, "@@ZXLBRACE@@", bytes.text([123]))
        set zx_bh_script to text.replace(zx_bh_script, "@@ZXRBRACE@@", bytes.text([125]))
        give back {ok: yes, shell: zx_bh_shell, script: zx_bh_script, message: "", db: zx_bh_db, command: zx_bh_command}
    end
    to zx_shell_hook(zx_sh_shell, zx_sh_options)
        set zx_sh_built to zx_build_shell_hook(zx_sh_shell, zx_sh_options)
        give back zx_sh_built.script
    end

    // ---- CLI parsing and commands ----------------------------------------
    to zx_help_text()
        set zx_ht_lines to [APP_NAME + " " + APP_VERSION + " - frecency-ranked directory jumper", "", "Usage:", "  rb run src/app-zoxide.rb [options] add [DIRECTORY]", "  rb run src/app-zoxide.rb [options] query [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] zi [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] remove [DIRECTORY]", "  rb run src/app-zoxide.rb [options] init [bash|zsh|fish]", "  rb run src/app-zoxide.rb [options] import FILE", "  rb run src/app-zoxide.rb [options] export FILE", "  rb run src/app-zoxide.rb [options] list [KEYWORDS...]", "  rb run src/app-zoxide.rb [options] doctor", "", "Options:", "  --db FILE            database path (default ~/.zoxide.db or per-user runtime fallback)", "  --now SECONDS        injected clock for deterministic runs", "  --exclude PATTERN    exclude a path glob or regular expression (repeatable)", "  --exclude-file FILE  read exclusion patterns from FILE", "  --score N            rank increment for add (default 1)", "  --keys LIST          comma or space separated picker keys for zi", "  --pick N             select the Nth filtered match non-interactively", "  --list, -l           list every matching path instead of only the best", "  --json               print machine-readable JSON", "  --no-merge           replace the database instead of merging on save", "  --rebuild            rewrite a normalized database during doctor", "  --shell NAME         shell for init/hook (bash, zsh, fish)", "  --command NAME       executable used in generated shell hooks (default zoxide)", "  --help, -h           show this help", "  --version, -V        show the version", "", "Commands default to query when omitted. z and zi are accepted aliases.", "The database is authenticated with keyed HMAC-SHA-256 and written through a unique temporary file", "plus atomic rename. Legacy path|rank|timestamp databases are backed up and migrated;", "corrupt databases are quarantined and rebuilt from verified backups only."]
        give back text.join(zx_ht_lines, "\n")
    end
    to zx_is_command(zx_ic_value)
        for each zx_ic_name in ["add", "query", "z", "zi", "interactive", "remove", "rm", "init", "hook", "import", "export", "list", "ls", "doctor", "help", "version"]
            if zx_ic_value is zx_ic_name then
                give back yes
            end
        end
        give back no
    end
    to zx_split_keys(zx_sk_value)
        set zx_sk_clean to text.replace(zx_text_or(zx_sk_value, ""), ",", " ")
        set zx_sk_out to []
        for each zx_sk_part in text.split(zx_sk_clean, " ")
            set zx_sk_key to text.trim(zx_sk_part)
            if zx_sk_key is not "" then
                set zx_sk_out to push(zx_sk_out, zx_sk_key)
            end
        end
        give back zx_sk_out
    end
    to zx_option_path_value_valid(zx_opv_value)
        if not is_text(zx_opv_value) then
            give back no
        end
        if text.trim(zx_opv_value) is "" then
            give back no
        end
        if zx_byte_length(zx_opv_value) > MAX_PATH_LENGTH then
            give back no
        end
        if zx_text_has_control(zx_opv_value) or text.contains(zx_opv_value, NUL_BYTE) then
            give back no
        end
        give back yes
    end
    to zx_option_shell_value_valid(zx_osv_value)
        if not is_text(zx_osv_value) then
            give back no
        end
        set zx_osv_clean to text.lowercase(text.trim(zx_osv_value))
        if zx_osv_clean is SHELL_BASH or zx_osv_clean is SHELL_ZSH or zx_osv_clean is SHELL_FISH or zx_osv_clean is "sh" or zx_osv_clean is "auto" then
            give back yes
        end
        give back no
    end
    to zx_parse_args(zx_par_argv)
        set zx_par_o to {command: "", args: [], db: zx_default_db_path(), now: nothing, exclusions: [], exclude_files: [], keys: nothing, pick_index: nothing, list: no, json: no, help: no, version: no, shell: nothing, hook_command: nothing, merge: yes, score: DEFAULT_SCORE_INCREMENT, rebuild: no, errors: []}
        if not is_list(zx_par_argv) then
            set zx_par_o.errors to push(zx_par_o.errors, "arguments must be a list of text values")
            give back zx_par_o
        end
        set zx_par_i to 0
        set zx_par_stop to no
        set zx_par_size to length(zx_par_argv)
        while zx_par_i < zx_par_size
            if not is_text(zx_par_argv[zx_par_i]) then
                set zx_par_o.errors to push(zx_par_o.errors, "argument " + to_text(zx_par_i) + " must be text")
                give back zx_par_o
            end
            set zx_par_i to zx_par_i + 1
        end
        set zx_par_i to 0
        while zx_par_i < zx_par_size
            set zx_par_arg to zx_par_argv[zx_par_i]
            if zx_par_stop is yes then
                set zx_par_o.args to push(zx_par_o.args, zx_par_arg)
            else if zx_par_arg is "--" then
                set zx_par_stop to yes
            else if zx_par_arg is "--help" or zx_par_arg is "-h" then
                set zx_par_o.help to yes
            else if zx_par_arg is "--version" or zx_par_arg is "-V" then
                set zx_par_o.version to yes
            else if zx_par_arg is "--json" then
                set zx_par_o.json to yes
            else if zx_par_arg is "--list" or zx_par_arg is "-l" then
                set zx_par_o.list to yes
            else if zx_par_arg is "--rebuild" then
                set zx_par_o.rebuild to yes
            else if zx_par_arg is "--no-merge" then
                set zx_par_o.merge to no
            else if zx_par_arg is "--exclude" or zx_par_arg is "-x" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.exclusions to push(zx_par_o.exclusions, to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--exclude=") then
                set zx_par_o.exclusions to push(zx_par_o.exclusions, text.slice(zx_par_arg, 10, length(zx_par_arg) - 10))
            else if zx_par_arg is "--exclude-file" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.exclude_files to push(zx_par_o.exclude_files, to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--exclude-file=") then
                set zx_par_o.exclude_files to push(zx_par_o.exclude_files, text.slice(zx_par_arg, 15, length(zx_par_arg) - 15))
            else if zx_par_arg is "--db" or zx_par_arg is "--database" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_db_val to to_text(zx_par_argv[zx_par_i])
                    if zx_option_path_value_valid(zx_par_db_val) is no then
                        set zx_par_o.errors to push(zx_par_o.errors, "--db expects a non-empty valid path")
                    else
                        set zx_par_o.db to zx_par_db_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--db=") then
                set zx_par_db_val to text.slice(zx_par_arg, 5, length(zx_par_arg) - 5)
                if zx_option_path_value_valid(zx_par_db_val) is no then
                    set zx_par_o.errors to push(zx_par_o.errors, "--db expects a non-empty valid path")
                else
                    set zx_par_o.db to zx_par_db_val
                end
            else if text.starts_with(zx_par_arg, "--database=") then
                set zx_par_db_val to text.slice(zx_par_arg, 11, length(zx_par_arg) - 11)
                if zx_option_path_value_valid(zx_par_db_val) is no then
                    set zx_par_o.errors to push(zx_par_o.errors, "--db expects a non-empty valid path")
                else
                    set zx_par_o.db to zx_par_db_val
                end
            else if zx_par_arg is "--now" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_now_val to zx_int_in_range(to_text(zx_par_argv[zx_par_i]), 0, MAX_SAFE_INTEGER)
                    if zx_par_now_val is nothing then
                        set zx_par_o.errors to push(zx_par_o.errors, "--now expects a non-negative integer")
                    else
                        set zx_par_o.now to zx_par_now_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--now=") then
                set zx_par_now_val to zx_int_in_range(text.slice(zx_par_arg, 6, length(zx_par_arg) - 6), 0, MAX_SAFE_INTEGER)
                if zx_par_now_val is nothing then
                    set zx_par_o.errors to push(zx_par_o.errors, "--now expects a non-negative integer")
                else
                    set zx_par_o.now to zx_par_now_val
                end
            else if zx_par_arg is "--keys" or zx_par_arg is "--key" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_o.keys to zx_split_keys(to_text(zx_par_argv[zx_par_i]))
                end
            else if text.starts_with(zx_par_arg, "--keys=") then
                set zx_par_o.keys to zx_split_keys(text.slice(zx_par_arg, 7, length(zx_par_arg) - 7))
            else if zx_par_arg is "--pick" or zx_par_arg is "--index" or zx_par_arg is "--select" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_pick_val to zx_int_in_range(to_text(zx_par_argv[zx_par_i]), 0, MAX_ENTRIES)
                    if zx_par_pick_val is nothing then
                        set zx_par_o.errors to push(zx_par_o.errors, "--pick expects a non-negative integer")
                    else
                        set zx_par_o.pick_index to zx_par_pick_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--pick=") then
                set zx_par_pick_val to zx_int_in_range(text.slice(zx_par_arg, 7, length(zx_par_arg) - 7), 0, MAX_ENTRIES)
                if zx_par_pick_val is nothing then
                    set zx_par_o.errors to push(zx_par_o.errors, "--pick expects a non-negative integer")
                else
                    set zx_par_o.pick_index to zx_par_pick_val
                end
            else if zx_par_arg is "--score" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_score_val to zx_int_in_range(to_text(zx_par_argv[zx_par_i]), 1, MAX_RANK)
                    if zx_par_score_val is nothing then
                        set zx_par_o.errors to push(zx_par_o.errors, "--score expects a positive integer")
                    else
                        set zx_par_o.score to zx_par_score_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--score=") then
                set zx_par_score_val to zx_int_in_range(text.slice(zx_par_arg, 8, length(zx_par_arg) - 8), 1, MAX_RANK)
                if zx_par_score_val is nothing then
                    set zx_par_o.errors to push(zx_par_o.errors, "--score expects a positive integer")
                else
                    set zx_par_o.score to zx_par_score_val
                end
            else if zx_par_arg is "--command" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_cmd_val to to_text(zx_par_argv[zx_par_i])
                    if zx_safe_hook_command(text.trim(zx_par_cmd_val)) is "" then
                        set zx_par_o.errors to push(zx_par_o.errors, "hook command contains unsafe characters")
                    else
                        set zx_par_o.hook_command to zx_par_cmd_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--command=") then
                set zx_par_cmd_val to text.slice(zx_par_arg, 10, length(zx_par_arg) - 10)
                if zx_safe_hook_command(text.trim(zx_par_cmd_val)) is "" then
                    set zx_par_o.errors to push(zx_par_o.errors, "hook command contains unsafe characters")
                else
                    set zx_par_o.hook_command to zx_par_cmd_val
                end
            else if zx_par_arg is "--shell" then
                set zx_par_i to zx_par_i + 1
                if zx_par_i >= zx_par_size then
                    set zx_par_o.errors to push(zx_par_o.errors, zx_par_arg + " needs a value")
                else
                    set zx_par_shell_val to to_text(zx_par_argv[zx_par_i])
                    if zx_option_shell_value_valid(zx_par_shell_val) is no then
                        set zx_par_o.errors to push(zx_par_o.errors, "--shell expects bash, zsh or fish")
                    else
                        set zx_par_o.shell to zx_par_shell_val
                    end
                end
            else if text.starts_with(zx_par_arg, "--shell=") then
                set zx_par_shell_val to text.slice(zx_par_arg, 8, length(zx_par_arg) - 8)
                if zx_option_shell_value_valid(zx_par_shell_val) is no then
                    set zx_par_o.errors to push(zx_par_o.errors, "--shell expects bash, zsh or fish")
                else
                    set zx_par_o.shell to zx_par_shell_val
                end
            else if zx_par_o.command is "" and zx_is_command(zx_par_arg) then
                set zx_par_o.command to zx_par_arg
            else if zx_par_o.command is "" and text.starts_with(zx_par_arg, "-") then
                set zx_par_o.errors to push(zx_par_o.errors, "Unknown option: " + zx_par_arg)
            else
                set zx_par_o.args to push(zx_par_o.args, zx_par_arg)
            end
            set zx_par_i to zx_par_i + 1
        end
        give back zx_par_o
    end
    to zx_load_exclusions(zx_le_options)
        set zx_le_opts to zx_record_or(zx_le_options)
        set zx_le_out to []
        set zx_le_errors to []
        for each zx_le_inline in zx_list_or(zx_get(zx_le_opts, "exclusions", []))
            if not is_text(zx_le_inline) then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern must be text")
            else if zx_byte_length(zx_le_inline) > MAX_EXCLUDE_PATTERN then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern is too long")
            else if text.contains(zx_le_inline, NUL_BYTE) then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern contains NUL")
            else if zx_text_has_control(zx_le_inline) then
                set zx_le_errors to push(zx_le_errors, "exclusion pattern contains control characters")
            else if text.trim(zx_le_inline) is not "" then
                set zx_le_out to push(zx_le_out, zx_le_inline)
            end
            if length(zx_le_out) > MAX_EXCLUDE_PATTERNS then
                set zx_le_errors to push(zx_le_errors, "too many exclusion patterns")
                break
            end
        end
        for each zx_le_file in zx_list_or(zx_get(zx_le_opts, "exclude_files", []))
            if not is_text(zx_le_file) or zx_le_file is "" then
                set zx_le_errors to push(zx_le_errors, "exclude file path must be text")
            else
                set zx_le_read to zx_read_bounded_regular_file(zx_le_file, MAX_EXCLUDE_BYTES)
                if zx_le_read.ok is no then
                    if zx_get(zx_le_read, "missing", no) is yes then
                        set zx_le_errors to push(zx_le_errors, "exclude file not found: " + zx_le_file)
                    else
                        set zx_le_errors to push(zx_le_errors, "cannot read exclude file " + zx_le_file + ": " + zx_le_read.message)
                    end
                else
                    for each zx_le_raw in zx_split_lines(zx_le_read.text)
                        set zx_le_line to zx_le_raw
                        if text.ends_with(zx_le_line, CR_TEXT) then
                            set zx_le_line to text.slice(zx_le_line, 0, length(zx_le_line) - 1)
                        end
                        set zx_le_line to text.trim(zx_le_line)
                        if zx_le_line is not "" and text.starts_with(zx_le_line, "#") is no then
                            if zx_byte_length(zx_le_line) > MAX_EXCLUDE_PATTERN then
                                set zx_le_errors to push(zx_le_errors, "exclusion pattern in file is too long")
                                break
                            end
                            if zx_text_has_control(zx_le_line) then
                                set zx_le_errors to push(zx_le_errors, "exclusion pattern in file contains control characters")
                                break
                            end
                            if length(zx_le_out) >= MAX_EXCLUDE_PATTERNS then
                                set zx_le_errors to push(zx_le_errors, "too many exclusion patterns")
                                break
                            end
                            set zx_le_out to push(zx_le_out, zx_le_line)
                        end
                    end
                end
            end
            if length(zx_le_errors) > 0 then
                break
            end
        end
        give back {exclusions: zx_le_out, errors: zx_le_errors}
    end
    to zx_json_entries(zx_je_entries)
        set zx_je_out to []
        for each zx_je_entry in zx_je_entries
            set zx_je_out to push(zx_je_out, {path: zx_je_entry.path, rank: zx_je_entry.rank, last_accessed: zx_je_entry.last_accessed, score: zx_je_entry.score})
        end
        give back zx_je_out
    end
    to zx_run_cli(zx_rc_options)
        set zx_rc_o to zx_record_or(zx_rc_options)
        if zx_get(zx_rc_o, "help", no) is yes then
            give back {ok: yes, output: zx_help_text(), exit_code: 0, message: ""}
        end
        if zx_get(zx_rc_o, "version", no) is yes then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, exit_code: 0, message: ""}
        end
        if length(zx_get(zx_rc_o, "errors", [])) > 0 then
            give back {ok: no, output: "", exit_code: 2, message: text.join(zx_get(zx_rc_o, "errors", []), "; ")}
        end
        set zx_rc_now to zx_get(zx_rc_o, "now", nothing)
        if zx_rc_now is nothing then
            set zx_rc_now to floor(time.now().seconds)
        end
        set zx_rc_now_i to zx_int_in_range(zx_rc_now, 0, MAX_SAFE_INTEGER)
        if zx_rc_now_i is nothing then
            give back {ok: no, output: "", exit_code: 2, message: "invalid --now value; expected a non-negative integer"}
        end
        set zx_rc_now to zx_rc_now_i
        set zx_rc_ex to zx_load_exclusions(zx_rc_o)
        if length(zx_rc_ex.errors) > 0 then
            give back {ok: no, output: "", exit_code: 2, message: text.join(zx_rc_ex.errors, "; ")}
        end
        set zx_rc_exclusions to zx_rc_ex.exclusions
        set zx_rc_db_path to zx_get(zx_rc_o, "db", nothing)
        if not is_text(zx_rc_db_path) or zx_rc_db_path is "" then
            set zx_rc_db_path to zx_default_db_path()
        end
        set zx_rc_token to zx_unique_token()
        set zx_rc_command to zx_get(zx_rc_o, "command", "")
        set zx_rc_args to zx_list_or(zx_get(zx_rc_o, "args", []))
        if zx_rc_command is "" and zx_get(zx_rc_o, "shell", nothing) is not nothing then
            set zx_rc_command to "init"
        end
        if zx_rc_command is "" then
            set zx_rc_command to "query"
        end
        if zx_rc_command is "z" then
            set zx_rc_command to "query"
        end
        if zx_rc_command is "rm" then
            set zx_rc_command to "remove"
        end
        if zx_rc_command is "ls" then
            set zx_rc_command to "list"
        end
        if zx_rc_command is "interactive" then
            set zx_rc_command to "zi"
        end
        if zx_rc_command is "hook" then
            set zx_rc_command to "init"
        end
        if zx_rc_command is "help" then
            give back {ok: yes, output: zx_help_text(), exit_code: 0, message: ""}
        end
        if zx_rc_command is "version" then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, exit_code: 0, message: ""}
        end
        if zx_rc_command is "init" then
            if length(zx_rc_args) > 1 then
                give back {ok: no, output: "", exit_code: 2, message: "init accepts at most one shell"}
            end
            set zx_rc_shell to zx_get(zx_rc_o, "shell", nothing)
            if zx_rc_shell is nothing and length(zx_rc_args) > 0 then
                set zx_rc_shell to zx_rc_args[0]
            end
            if zx_rc_shell is nothing then
                set zx_rc_shell to SHELL_BASH
            end
            if zx_option_shell_value_valid(zx_rc_shell) is no then
                give back {ok: no, output: "", exit_code: 2, message: "--shell expects bash, zsh or fish"}
            end
            set zx_rc_hook_command to zx_get(zx_rc_o, "hook_command", nothing)
            if zx_rc_hook_command is nothing then
                set zx_rc_hook_command to DEFAULT_HOOK_COMMAND
            end
            set zx_rc_built to zx_build_shell_hook(zx_rc_shell, {exclusions: zx_rc_exclusions, command: zx_rc_hook_command, db: zx_rc_db_path})
            if zx_rc_built.ok is no then
                give back {ok: no, output: "", exit_code: 2, message: zx_rc_built.message}
            end
            give back {ok: yes, output: zx_rc_built.script, exit_code: 0, message: ""}
        end
        if zx_rc_command is "add" then
            if length(zx_rc_args) > 1 then
                give back {ok: no, output: "", exit_code: 2, message: "add accepts at most one directory"}
            end
            set zx_rc_target to to_text(path.resolve("."))
            if length(zx_rc_args) > 0 then
                set zx_rc_target to zx_text_or(zx_rc_args[0], zx_rc_target)
            end
            set zx_rc_added to zx_add_persistent(zx_rc_target, {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token, exclusions: zx_rc_exclusions, increment: zx_get(zx_rc_o, "score", DEFAULT_SCORE_INCREMENT), merge: zx_get(zx_rc_o, "merge", yes), resolve: yes})
            if zx_rc_added.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_added.message}
            end
            if zx_rc_added.excluded is yes then
                give back {ok: yes, output: "", exit_code: 0, message: zx_rc_added.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_added.entry.path, rank: zx_rc_added.entry.rank, last_accessed: zx_rc_added.entry.last_accessed, score: zx_rc_added.score}), exit_code: 0, message: zx_rc_added.message}
            end
            give back {ok: yes, output: "", exit_code: 0, message: zx_rc_added.message}
        end
        if zx_rc_command is "remove" then
            if length(zx_rc_args) > 1 then
                give back {ok: no, output: "", exit_code: 2, message: "remove accepts at most one directory"}
            end
            set zx_rc_target to to_text(path.resolve("."))
            if length(zx_rc_args) > 0 then
                set zx_rc_target to zx_text_or(zx_rc_args[0], zx_rc_target)
            end
            set zx_rc_removed to zx_remove_persistent(zx_rc_target, {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token, merge: zx_get(zx_rc_o, "merge", yes), resolve: yes})
            if zx_rc_removed.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_removed.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_target, removed: zx_rc_removed.removed, count: length(zx_rc_removed.db.entries)}), exit_code: 0, message: zx_rc_removed.message}
            end
            give back {ok: yes, output: "", exit_code: 0, message: zx_rc_removed.message}
        end
        if zx_rc_command is "import" then
            if length(zx_rc_args) < 1 then
                give back {ok: no, output: "", exit_code: 2, message: "import needs a file"}
            end
            if length(zx_rc_args) > 1 then
                give back {ok: no, output: "", exit_code: 2, message: "import accepts exactly one file"}
            end
            set zx_rc_imported to zx_import_database(zx_rc_args[0], {db: zx_rc_db_path, now: zx_rc_now, token: zx_rc_token, exclusions: zx_rc_exclusions, merge: zx_get(zx_rc_o, "merge", yes)})
            if zx_rc_imported.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_imported.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({imported: zx_rc_imported.imported, path: zx_rc_db_path, message: zx_rc_imported.message}), exit_code: 0, message: zx_rc_imported.message}
            end
            give back {ok: yes, output: "Imported " + to_text(zx_rc_imported.imported) + " entries.", exit_code: 0, message: zx_rc_imported.message}
        end
        if zx_rc_command is "export" then
            if length(zx_rc_args) < 1 then
                give back {ok: no, output: "", exit_code: 2, message: "export needs a file"}
            end
            if length(zx_rc_args) > 1 then
                give back {ok: no, output: "", exit_code: 2, message: "export accepts exactly one file"}
            end
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_exported to zx_export_database(zx_rc_opened.db, zx_rc_args[0], {token: zx_rc_token})
            if zx_rc_exported.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_exported.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({exported: length(zx_rc_opened.db.entries), path: zx_rc_exported.path, bytes: zx_rc_exported.bytes}), exit_code: 0, message: ""}
            end
            give back {ok: yes, output: "Exported " + to_text(length(zx_rc_opened.db.entries)) + " entries.", exit_code: 0, message: ""}
        end
        if zx_rc_command is "doctor" then
            if length(zx_rc_args) > 0 then
                give back {ok: no, output: "", exit_code: 2, message: "doctor accepts no arguments"}
            end
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                if zx_get(zx_rc_o, "rebuild", no) is yes then
                    give back {ok: no, output: "", exit_code: 3, message: "cannot rebuild database: " + zx_rc_opened.message}
                end
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_saved to nothing
            set zx_rc_rebuilt to no
            if zx_get(zx_rc_o, "rebuild", no) is yes then
                set zx_rc_saved to zx_rebuild_database_locked(zx_rc_opened.path, {token: zx_rc_token, now: zx_rc_now})
                if zx_rc_saved.ok is no then
                    give back {ok: no, output: "", exit_code: 3, message: "cannot rebuild database: " + zx_rc_saved.message}
                end
                set zx_rc_rebuilt to yes
            end
            set zx_rc_report to {path: zx_rc_opened.path, entries: length(zx_rc_opened.db.entries), missing: zx_rc_opened.missing, corrupt: zx_rc_opened.corrupt, recovered: zx_rc_opened.recovered, legacy: zx_rc_opened.legacy, migrated: zx_rc_opened.migrated, rebuilt: zx_rc_rebuilt, source: zx_rc_opened.source, quarantine: zx_rc_opened.quarantine, message: zx_rc_opened.message}
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_rc_report), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: "Database: " + zx_rc_opened.path + "\nEntries: " + to_text(length(zx_rc_opened.db.entries)) + "\nSource: " + zx_rc_opened.source + "\nCorrupt: " + to_text(zx_rc_opened.corrupt) + "\nRecovered: " + to_text(zx_rc_opened.recovered) + "\nLegacy migrated: " + to_text(zx_rc_opened.migrated) + "\nRebuilt: " + to_text(zx_rc_rebuilt), exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "list" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_matches to zx_query_entries(zx_rc_opened.db, zx_rc_query, zx_rc_now, {exclusions: zx_rc_exclusions, limit: MAX_SEARCH_RESULTS})
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_json_entries(zx_rc_matches)), exit_code: 0, message: zx_rc_opened.message}
            end
            set zx_rc_paths to []
            for each zx_rc_match in zx_rc_matches
                set zx_rc_paths to push(zx_rc_paths, zx_format_path_record(zx_rc_match.path))
            end
            give back {ok: yes, output: text.join(zx_rc_paths, "\n"), exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "query" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_matches to zx_query_entries(zx_rc_opened.db, zx_rc_query, zx_rc_now, {exclusions: zx_rc_exclusions, limit: MAX_SEARCH_RESULTS})
            if zx_get(zx_rc_o, "list", no) is yes then
                if zx_get(zx_rc_o, "json", no) is yes then
                    give back {ok: yes, output: json.stringify(zx_json_entries(zx_rc_matches)), exit_code: 0, message: zx_rc_opened.message}
                end
                set zx_rc_paths to []
                for each zx_rc_match in zx_rc_matches
                    set zx_rc_paths to push(zx_rc_paths, zx_format_path_record(zx_rc_match.path))
                end
                give back {ok: yes, output: text.join(zx_rc_paths, "\n"), exit_code: 0, message: zx_rc_opened.message}
            end
            if length(zx_rc_matches) is 0 then
                give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + zx_sanitize_output(text.trim(zx_rc_query)) + "'"}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify(zx_json_entries([zx_rc_matches[0]])), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: zx_format_path_record(zx_rc_matches[0].path), exit_code: 0, message: zx_rc_opened.message}
        end
        if zx_rc_command is "zi" then
            set zx_rc_opened to zx_open_database(zx_rc_db_path, {now: zx_rc_now, token: zx_rc_token, migrate: yes})
            if zx_rc_opened.ok is no then
                give back {ok: no, output: "", exit_code: 3, message: zx_rc_opened.message}
            end
            set zx_rc_query to text.join(zx_rc_args, " ")
            set zx_rc_keys to zx_get(zx_rc_o, "keys", nothing)
            set zx_rc_pick to zx_get(zx_rc_o, "pick_index", nothing)
            set zx_rc_selected to zx_interactive_select(zx_rc_opened.db, zx_rc_query, zx_rc_keys, zx_rc_now, {exclusions: zx_rc_exclusions, pick_index: zx_rc_pick})
            if zx_rc_keys is nothing and zx_rc_pick is nothing then
                if length(zx_rc_selected.matches) is 0 then
                    give back {ok: no, output: "", exit_code: 1, message: "no directory matches '" + zx_sanitize_output(text.trim(zx_rc_query)) + "'"}
                end
                set zx_rc_state to zx_picker_line_mode(zx_rc_selected.state)
                set zx_rc_selected to {ok: zx_rc_state.selected is not nothing, selected: zx_rc_state.selected, cancelled: zx_rc_state.cancelled, query: zx_rc_state.query, matches: zx_rc_state.filtered, state: zx_rc_state, message: zx_rc_state.message}
            end
            if zx_rc_selected.ok is no then
                give back {ok: no, output: "", exit_code: 1, message: zx_rc_selected.message}
            end
            if zx_get(zx_rc_o, "json", no) is yes then
                give back {ok: yes, output: json.stringify({path: zx_rc_selected.selected, query: zx_rc_selected.query}), exit_code: 0, message: zx_rc_opened.message}
            end
            give back {ok: yes, output: zx_format_path_record(zx_rc_selected.selected), exit_code: 0, message: zx_rc_opened.message}
        end
        give back {ok: no, output: "", exit_code: 2, message: "unknown command: " + zx_rc_command}
    end
    to zx_main(zx_mn_argv)
        set zx_mn_options to zx_parse_args(zx_mn_argv)
        set zx_mn_result to zx_run_cli(zx_mn_options)
        set zx_mn_raw_output to zx_get(zx_mn_result, "output", "")
        set zx_mn_output_lines to []
        for each zx_mn_line in text.split(zx_mn_raw_output, bytes.text([10]))
            set zx_mn_output_lines to push(zx_mn_output_lines, zx_sanitize_output(zx_mn_line))
        end
        set zx_mn_output to text.join(zx_mn_output_lines, bytes.text([10]))
        set zx_mn_message to zx_sanitize_message(zx_get(zx_mn_result, "message", ""))
        set zx_mn_result.output to zx_mn_output
        set zx_mn_result.message to zx_mn_message
        if zx_mn_result.output is not "" then
            say zx_mn_result.output
        end
        if zx_mn_result.ok is no and zx_mn_result.message is not "" then
            console.error("Error: " + zx_mn_result.message)
        else if zx_mn_result.ok is yes and zx_mn_result.message is not "" then
            console.error("Warning: " + zx_mn_result.message)
        end
        give back zx_mn_result
    end
    to zx_exit_status(zx_es_result)
        if is_record(zx_es_result) is no then
            give back 1
        end
        if zx_get(zx_es_result, "ok", no) is yes then
            give back 0
        end
        set zx_es_raw to zx_get(zx_es_result, "exit_code", 1)
        if is_number(zx_es_raw) is no or zx_finite_number(zx_es_raw) is no then
            give back 1
        end
        set zx_es_code to nothing
        try
            set zx_es_code to floor(zx_es_raw)
        catch zx_es_problem
            give back 1
        end
        if zx_es_code is not zx_es_raw or zx_es_code < 1 or zx_es_code > 255 then
            give back 1
        end
        give back zx_es_code
    end

    to zx_entrypoint_argv(zx_ep_argv)
        set zx_ep_result to zx_main(zx_ep_argv)
        give back {result: zx_ep_result, exit_code: zx_exit_status(zx_ep_result)}
    end

    // ---- Friendly public wrappers ----------------------------------------
    to entrypoint(zx_p1)
        give back zx_entrypoint_argv(zx_p1)
    end
    to production_entrypoint(zx_p1)
        // Production CLI entrypoint refuses fail-open test metadata injection:
        // if any in-process importer installed the explicit test provider seam,
        // fail fast instead of trusting forged UID/mode/symlink/clock metadata.
        if zx_test_os_provider_get() is not nothing then
            set zx_pe_reject to {ok: no, exit_code: 3, output: "", stdout: "", message: "test OS provider seam is active in production entrypoint"}
            give back {result: zx_pe_reject, exit_code: 3}
        end
        give back zx_entrypoint_argv(zx_p1)
    end
    to exit_status(zx_p1)
        give back zx_exit_status(zx_p1)
    end
    to add_visit(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_add_visit(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to add_persistent(zx_p1, zx_p2)
        give back zx_add_persistent(zx_p1, zx_p2)
    end
    to remove_persistent(zx_p1, zx_p2)
        give back zx_remove_persistent(zx_p1, zx_p2)
    end
    to frecency(zx_p1, zx_p2)
        give back zx_frecency(zx_p1, zx_p2)
    end
    to query_entries(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_query_entries(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to resolve_query(zx_p1, zx_p2, zx_p3, zx_p4)
        give back zx_resolve_query(zx_p1, zx_p2, zx_p3, zx_p4)
    end
    to interactive_select(zx_p1, zx_p2, zx_p3, zx_p4, zx_p5)
        give back zx_interactive_select(zx_p1, zx_p2, zx_p3, zx_p4, zx_p5)
    end
    to shell_hook(zx_p1, zx_p2)
        give back zx_shell_hook(zx_p1, zx_p2)
    end
    to build_shell_hook(zx_p1, zx_p2)
        give back zx_build_shell_hook(zx_p1, zx_p2)
    end
    to is_excluded(zx_p1, zx_p2)
        give back zx_excluded(zx_p1, zx_p2)
    end
    to glob_match(zx_p1, zx_p2)
        give back zx_glob_match(zx_p1, zx_p2)
    end
    to format_database(zx_p1)
        give back zx_format_database(zx_p1)
    end
    to parse_database(zx_p1, zx_p2)
        give back zx_parse_database(zx_p1, zx_p2)
    end
    to load_database(zx_p1)
        give back zx_load_database(zx_p1)
    end
    to save_database(zx_p1, zx_p2, zx_p3)
        give back zx_save_database(zx_p1, zx_p2, zx_p3)
    end
    to open_database(zx_p1, zx_p2)
        give back zx_open_database(zx_p1, zx_p2)
    end
    to import_database(zx_p1, zx_p2)
        give back zx_import_database(zx_p1, zx_p2)
    end
    to export_database(zx_p1, zx_p2, zx_p3)
        give back zx_export_database(zx_p1, zx_p2, zx_p3)
    end
    to main(zx_p1)
        give back zx_main(zx_p1)
    end
    export all
end
