import ApiFormat
constant STATE_VERSION to 1
constant BACKUP_SUFFIX to ".bak"
constant LOCK_SUFFIX to ".lock"
constant DEFAULT_HISTORY_LIMIT to 200
constant MAX_HISTORY_LIMIT to 5000
constant MAX_HISTORY_FILE_LINES to 10000
constant MAX_HISTORY_LINE_BYTES to 65536
constant MAX_STATE_FILE_BYTES to 8388608
constant MAX_HISTORY_READ_BYTES to 8650752
constant MAX_REDACT_DEPTH to 64
constant MAX_REDACT_NODES to 200000
to state_has_key(shk_record, shk_name)
    if is_record(shk_record) is no then
        give back no
    end
    for each shk_key in keys(shk_record)
        if shk_key is shk_name then
            give back yes
        end
    end
    give back no
end
to state_field(shk_record, shk_name, shk_fallback)
    if is_record(shk_record) is no then
        give back shk_fallback
    end
    for each shk_key in keys(shk_record)
        if shk_key is shk_name then
            give back collections.field(shk_record, shk_key)
        end
    end
    give back shk_fallback
end
to is_finite_number(ifn_value)
    if is_number(ifn_value) is no then
        give back no
    end
    if ifn_value is not ifn_value then
        give back no
    end
    if ifn_value - ifn_value is not 0 then
        give back no
    end
    give back yes
end
to as_text(at_value)
    if at_value is nothing then
        give back ""
    end
    give back to_text(at_value)
end
to as_blank(ab_value)
    if is_text(ab_value) is no then
        give back yes
    end
    give back trim(ab_value) is ""
end
to as_list_slice(als_items, als_start, als_count)
    set als_out to []
    if is_list(als_items) is no then
        give back als_out
    end
    if is_number(als_start) is no or is_number(als_count) is no then
        give back als_out
    end
    set als_i to als_start
    set als_end to als_start + als_count
    while als_i < als_end and als_i < length(als_items)
        if als_i >= 0 then
            append("als_out", als_items[als_i])
        end
        set als_i to als_i + 1
    end
    give back als_out
end
to as_record_get(arg_record, arg_name, arg_fallback)
    if is_record(arg_record) is no then
        give back arg_fallback
    end
    for each arg_key in keys(arg_record)
        if arg_key is arg_name then
            set arg_found to collections.field(arg_record, arg_key)
            if arg_found is not nothing then
                give back arg_found
            end
            give back arg_fallback
        end
    end
    give back arg_fallback
end
to as_number_or(ano_value, ano_fallback)
    if is_number(ano_value) then
        if is_finite_number(ano_value) is yes then
            give back ano_value
        end
        give back ano_fallback
    end
    if is_text(ano_value) is no then
        give back ano_fallback
    end
    set ano_cleaned to trim(ano_value)
    if regex.is_match(ano_cleaned, "^[+-]?[0-9]+(\\.[0-9]+)?$") is no then
        give back ano_fallback
    end
    set ano_parsed to nothing
    try
        set ano_parsed to to_number(ano_cleaned)
    catch ano_error
        set ano_parsed to nothing
    end
    if ano_parsed is nothing then
        give back ano_fallback
    end
    if is_finite_number(ano_parsed) is no then
        give back ano_fallback
    end
    give back ano_parsed
end
to as_nonnegative(an_value)
    if is_finite_number(an_value) is no then
        give back 0
    end
    if an_value < 0 then
        give back 0
    end
    give back an_value
end
to as_clamp(ac_value, ac_low, ac_high)
    if is_finite_number(ac_value) is no then
        if is_finite_number(ac_low) then
            give back ac_low
        end
        give back 0
    end
    if is_finite_number(ac_low) then
        if ac_value < ac_low then
            give back ac_low
        end
    end
    if is_finite_number(ac_high) then
        if ac_value > ac_high then
            give back ac_high
        end
    end
    give back ac_value
end
to current_pid()
    try
        set cp_stat to files.read("/proc/self/stat")
        for each cp_word in text.split(cp_stat, " ")
            if cp_word is not "" then
                set cp_pid to as_number_or(cp_word, 0)
                if cp_pid > 0 then
                    give back cp_pid
                end
            end
        end
    catch cp_error
        give back 0
    end
    give back 0
end
to normalize_path(np_path)
    if is_text(np_path) is no then
        give back ""
    end
    set np_value to text.replace(np_path, "\\", "/")
    set np_absolute to starts_with(np_value, "/")
    set np_parts to text.split(np_value, "/")
    set np_stack to []
    for each np_part in np_parts
        if np_part is not "" and np_part is not "." then
            if np_part is ".." then
                if length(np_stack) > 0 then
                    if np_stack[length(np_stack) - 1] is not ".." then
                        set np_stack to take(np_stack, length(np_stack) - 1)
                    else if np_absolute is no then
                        set np_stack to push(np_stack, np_part)
                    end
                else if np_absolute is no then
                    set np_stack to push(np_stack, np_part)
                end
            else
                set np_stack to push(np_stack, np_part)
            end
        end
    end
    if np_absolute is yes then
        give back "/" + join(np_stack, "/")
    end
    if length(np_stack) is 0 then
        give back "."
    end
    give back join(np_stack, "/")
end
to path_real_or_empty(pre_path)
    if is_text(pre_path) is no or trim(pre_path) is "" then
        give back ""
    end
    try
        set pre_real to path.realpath(pre_path)
        if pre_real is not nothing then
            give back to_text(pre_real)
        end
    catch pre_error
        give back ""
    end
    give back ""
end
to path_lstat_or_nothing(pln_path)
    if is_text(pln_path) is no or trim(pln_path) is "" then
        give back nothing
    end
    try
        set pln_stat to path.lstat(pln_path)
        if is_record(pln_stat) then
            give back pln_stat
        end
    catch pln_error
        give back nothing
    end
    give back nothing
end
to path_parent_canonical(ppc_path)
    set ppc_parent to nothing
    set ppc_name to nothing
    try
        set ppc_parent to path.parent(ppc_path)
        set ppc_name to path.filename(ppc_path)
    catch ppc_error
        give back ""
    end
    if ppc_parent is nothing or ppc_name is nothing then
        give back ""
    end
    set ppc_parent_text to to_text(ppc_parent)
    set ppc_parent_real to path_real_or_empty(ppc_parent_text)
    if ppc_parent_real is "" then
        set ppc_parent_real to normalize_path(ppc_parent_text)
    end
    if ends_with(ppc_parent_real, "/") is yes and ppc_parent_real is not "/" then
        set ppc_parent_real to text.slice(ppc_parent_real, 0, length(ppc_parent_real) - 1)
    end
    if ppc_parent_real is "/" then
        give back "/" + to_text(ppc_name)
    end
    give back ppc_parent_real + "/" + to_text(ppc_name)
end
to paths_alias(pa_left, pa_right)
    if is_text(pa_left) is no or is_text(pa_right) is no then
        give back no
    end
    set pa_left_text to trim(pa_left)
    set pa_right_text to trim(pa_right)
    if pa_left_text is pa_right_text then
        give back yes
    end
    if normalize_path(pa_left_text) is normalize_path(pa_right_text) then
        give back yes
    end
    try
        if path.same_file(pa_left_text, pa_right_text) is yes then
            give back yes
        end
    catch pa_same_error
    end
    set pa_left_real to path_real_or_empty(pa_left_text)
    set pa_right_real to path_real_or_empty(pa_right_text)
    if pa_left_real is not "" and pa_right_real is not "" and pa_left_real is pa_right_real then
        give back yes
    end
    set pa_left_parent to path_parent_canonical(pa_left_text)
    set pa_right_parent to path_parent_canonical(pa_right_text)
    if pa_left_parent is not "" and pa_right_parent is not "" and pa_left_parent is pa_right_parent then
        give back yes
    end
    give back no
end
to as_map_new()
    give back collections.defaultdict(nothing)
end
to as_map_put(amp_map, amp_key, amp_value)
    give back collections.put(amp_map, amp_key, amp_value)
end
to as_map_get(amg_map, amg_key, amg_fallback)
    set amg_found to collections.get(amg_map, amg_key)
    if amg_found is nothing then
        give back amg_fallback
    end
    if amg_found.value is nothing then
        give back amg_fallback
    end
    give back amg_found.value
end
to as_remove_quiet(arq_path)
    if is_text(arq_path) is no then
        give back nothing
    end
    if trim(arq_path) is "" then
        give back nothing
    end
    if files.exists(arq_path) is no then
        give back nothing
    end
    try
        files.delete(arq_path)
    catch arq_error
        give back nothing
    end
    give back nothing
end
to unique_sidecar(us_base, us_content)
    set us_now to time.now()
    set us_digest to hash_sha256(us_base + "\n" + us_content + "\n" + to_text(us_now.seconds) + "\n" + to_text(us_now.nanoseconds) + "\n" + to_text(current_pid()) + "\n" + to_text(random()))
    set us_token to text.slice(us_digest, 0, 24)
    set us_attempt to 0
    while us_attempt < 128
        set us_suffix to us_token
        if us_attempt > 0 then
            set us_suffix to us_token + "." + to_text(us_attempt)
        end
        set us_candidate to us_base + "." + us_suffix
        set us_stat to path_lstat_or_nothing(us_candidate)
        if us_stat is nothing then
            give back us_candidate
        end
        set us_attempt to us_attempt + 1
    end
    give back ""
end
to write_exclusive_sidecar(wes_base, wes_content)
    set wes_content_text to as_text(wes_content)
    set wes_now to time.now()
    set wes_seed to hash_sha256(wes_base + "\n" + wes_content_text + "\n" + to_text(wes_now.seconds) + "\n" + to_text(wes_now.nanoseconds) + "\n" + to_text(current_pid()) + "\n" + to_text(random()))
    set wes_token to text.slice(wes_seed, 0, 24)
    set wes_attempt to 0
    while wes_attempt < 128
        set wes_suffix to wes_token
        if wes_attempt > 0 then
            set wes_suffix to wes_token + "." + to_text(wes_attempt)
        end
        set wes_candidate to wes_base + "." + wes_suffix
        set wes_created to no
        try
            if files.create_exclusive(wes_candidate, wes_content_text) is yes then
                set wes_created to yes
            end
        catch wes_create_error
            set wes_created to no
        end
        if wes_created is yes then
            set wes_stat to path_lstat_or_nothing(wes_candidate)
            if wes_stat is not nothing then
                if wes_stat.is_symlink is not yes and wes_stat.kind is "file" then
                    give back {ok: yes, path: wes_candidate, error: nothing}
                end
            end
            as_remove_quiet(wes_candidate)
            give back {ok: no, path: "", error: "temporary file verification failed: " + wes_candidate}
        end
        set wes_attempt to wes_attempt + 1
    end
    give back {ok: no, path: "", error: "cannot choose a unique temporary path for " + wes_base}
end
to file_is_safe_regular(fsr_path)
    set fsr_stat to path_lstat_or_nothing(fsr_path)
    if fsr_stat is nothing then
        give back {ok: yes, exists: no, stat: nothing, error: nothing}
    end
    if fsr_stat.is_symlink is yes or fsr_stat.kind is "symlink" then
        give back {ok: no, exists: yes, stat: fsr_stat, error: "refusing symbolic link path: " + fsr_path}
    end
    if fsr_stat.kind is not "file" then
        give back {ok: no, exists: yes, stat: fsr_stat, error: "refusing non-regular file path: " + fsr_path}
    end
    if is_finite_number(fsr_stat.size) is no or fsr_stat.size < 0 then
        give back {ok: no, exists: yes, stat: fsr_stat, error: "cannot verify file size: " + fsr_path}
    end
    give back {ok: yes, exists: yes, stat: fsr_stat, error: nothing}
end
to atomic_write(aw_path, aw_content, aw_label)
    if is_text(aw_path) is no then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    if trim(aw_path) is "" then
        give back {ok: no, path: "", backup: "", error: "no " + as_text(aw_label) + " path given"}
    end
    set aw_text to as_text(aw_content)
    set aw_backup to aw_path + BACKUP_SUFFIX
    set aw_check to file_is_safe_regular(aw_path)
    if aw_check.ok is no then
        give back {ok: no, path: aw_path, backup: "", error: aw_check.error}
    end
    set aw_backup_check to file_is_safe_regular(aw_backup)
    if aw_backup_check.ok is no then
        give back {ok: no, path: aw_path, backup: "", error: aw_backup_check.error}
    end
    set aw_temporary to ""
    set aw_backup_temporary to ""
    try
        if aw_check.exists is yes then
            if aw_check.stat.size > MAX_STATE_FILE_BYTES * 2 then
                give back {ok: no, path: aw_path, backup: "", error: "existing " + as_text(aw_label) + " file is too large to back up: " + aw_path}
            end
            set aw_current to files.read(aw_path)
            set aw_backup_stage to write_exclusive_sidecar(aw_backup + ".tmp", aw_current)
            if aw_backup_stage.ok is no then
                give back {ok: no, path: aw_path, backup: "", error: aw_backup_stage.error}
            end
            set aw_backup_temporary to aw_backup_stage.path
            files.rename(aw_backup_temporary, aw_backup)
            set aw_backup_temporary to ""
        end
        set aw_stage to write_exclusive_sidecar(aw_path + ".tmp", aw_text)
        if aw_stage.ok is no then
            as_remove_quiet(aw_backup_temporary)
            give back {ok: no, path: aw_path, backup: "", error: aw_stage.error}
        end
        set aw_temporary to aw_stage.path
        files.rename(aw_temporary, aw_path)
        set aw_temporary to ""
    catch error of Error aw_problem
        as_remove_quiet(aw_temporary)
        as_remove_quiet(aw_backup_temporary)
        give back {ok: no, path: aw_path, backup: "", error: "cannot write " + as_text(aw_label) + " " + aw_path + ": " + as_text(aw_problem.message)}
    end
    give back {ok: yes, path: aw_path, backup: aw_backup, error: nothing}
end
to read_text_file_limited(rtl_path, rtl_limit)
    if is_text(rtl_path) is no then
        give back {ok: no, text: "", error: "no file path given"}
    end
    if trim(rtl_path) is "" then
        give back {ok: no, text: "", error: "no file path given"}
    end
    set rtl_wanted_limit to MAX_STATE_FILE_BYTES
    if is_number(rtl_limit) then
        if is_finite_number(rtl_limit) is yes and rtl_limit >= 0 then
            set rtl_wanted_limit to math.floor(rtl_limit)
        end
    end
    set rtl_before to file_is_safe_regular(rtl_path)
    if rtl_before.ok is no then
        give back {ok: no, text: "", error: rtl_before.error}
    end
    if rtl_before.exists is no then
        give back {ok: no, text: "", error: "file not found: " + rtl_path}
    end
    if rtl_before.stat.size > rtl_wanted_limit then
        give back {ok: no, text: "", error: "file is too large: " + rtl_path}
    end
    set rtl_expected_size to rtl_before.stat.size
    try
        set rtl_text to files.read(rtl_path)
    catch error of Error rtl_problem
        give back {ok: no, text: "", error: "cannot read " + rtl_path + ": " + as_text(rtl_problem.message)}
    end
    set rtl_after to file_is_safe_regular(rtl_path)
    if rtl_after.ok is no or rtl_after.exists is no then
        give back {ok: no, text: "", error: "file changed while reading: " + rtl_path}
    end
    if rtl_after.stat.size is not rtl_expected_size then
        give back {ok: no, text: "", error: "file changed while reading: " + rtl_path}
    end
    if length(bytes.from_text(rtl_text)) > rtl_wanted_limit then
        give back {ok: no, text: "", error: "file is too large: " + rtl_path}
    end
    give back {ok: yes, text: rtl_text, error: nothing}
end
to read_text_file(rtf_path)
    give back read_text_file_limited(rtf_path, MAX_STATE_FILE_BYTES)
end
to strip_bom(sb_text)
    if is_text(sb_text) is no then
        give back ""
    end
    if length(sb_text) >= 1 then
        if text.slice(sb_text, 0, 1) is "\uFEFF" then
            give back text.slice(sb_text, 1, length(sb_text) - 1)
        end
    end
    give back sb_text
end
to write_report(wr_path, wr_report, wr_format)
    import ApiFormat
    set wr_wanted to lowercase(trim(as_text(wr_format)))
    set wr_content to json.stringify(wr_report)
    if wr_wanted is "text" then
        set wr_content to ApiFormat.format_report(wr_report)
        set wr_comparison to nothing
        if is_record(wr_report) then
            set wr_comparison to as_record_get(wr_report, "comparison", nothing)
        end
        if wr_comparison is not nothing then
            set wr_content to wr_content + "\n\n" + ApiFormat.format_comparison(wr_comparison)
        end
    end
    if wr_wanted is "tap" then
        set wr_content to ApiFormat.format_tap(wr_report)
    end
    if wr_wanted is "junit" then
        set wr_content to ApiFormat.format_junit(wr_report)
    end
    if length(wr_content) > 0 then
        if ends_with(wr_content, "\n") is no then
            set wr_content to wr_content + "\n"
        end
    end
    set wr_bytes to length(bytes.from_text(wr_content))
    if wr_bytes > MAX_STATE_FILE_BYTES then
        give back {ok: no, path: wr_path, backup: "", error: "report is too large: " + to_text(wr_bytes) + " bytes (max " + to_text(MAX_STATE_FILE_BYTES) + "); reduce response body sizes"}
    end
    give back atomic_write(wr_path, wr_content, "report")
end
to save_baseline(svb_path, svb_report)
    set svb_content to json.stringify(svb_report) + "\n"
    set svb_bytes to length(bytes.from_text(svb_content))
    if svb_bytes > MAX_STATE_FILE_BYTES then
        give back {ok: no, path: svb_path, backup: "", error: "baseline is too large: " + to_text(svb_bytes) + " bytes (max " + to_text(MAX_STATE_FILE_BYTES) + "); reduce response body sizes"}
    end
    give back atomic_write(svb_path, svb_content, "baseline")
end
constant MAX_REPORT_DEPTH to 64
constant MAX_REPORT_NODES to 200000
to validate_report_depth(vrd_value, vrd_depth)
    set vrd_tasks to collections.deque()
    set vrd_tasks to collections.push_right(vrd_tasks, {value: vrd_value, depth: vrd_depth})
    set vrd_count to 0
    while length(vrd_tasks) > 0
        set vrd_pop to collections.pop_right(vrd_tasks)
        set vrd_tasks to vrd_pop.deque
        set vrd_task to vrd_pop.value
        if vrd_task.depth > MAX_REPORT_DEPTH then
            give back {ok: no, error: "report nesting is too deep"}
        end
        if vrd_count >= MAX_REPORT_NODES then
            give back {ok: no, error: "report contains too many values"}
        end
        set vrd_count to vrd_count + 1
        set vrd_val to vrd_task.value
        if is_record(vrd_val) then
            set vrd_keys to keys(vrd_val)
            for each vrd_key in vrd_keys
                set vrd_tasks to collections.push_right(vrd_tasks, {value: collections.field(vrd_val, vrd_key), depth: vrd_task.depth + 1})
            end
        else if is_list(vrd_val) then
            for each vrd_item in vrd_val
                set vrd_tasks to collections.push_right(vrd_tasks, {value: vrd_item, depth: vrd_task.depth + 1})
            end
        end
    end
    give back {ok: yes, error: nothing}
end
to validate_report_text_field(vrt_record, vrt_name, vrt_label, vrt_allow_nothing)
    if state_has_key(vrt_record, vrt_name) is no then
        give back {ok: yes, error: nothing}
    end
    set vrt_value to state_field(vrt_record, vrt_name, nothing)
    if vrt_allow_nothing is yes and vrt_value is nothing then
        give back {ok: yes, error: nothing}
    end
    if is_text(vrt_value) is no then
        give back {ok: no, error: vrt_label + " must be text"}
    end
    give back {ok: yes, error: nothing}
end
to validate_report_bool_field(vrb_record, vrb_name, vrb_label, vrb_allow_nothing)
    if state_has_key(vrb_record, vrb_name) is no then
        give back {ok: yes, error: nothing}
    end
    set vrb_value to state_field(vrb_record, vrb_name, nothing)
    if vrb_allow_nothing is yes and vrb_value is nothing then
        give back {ok: yes, error: nothing}
    end
    if vrb_value is not yes and vrb_value is not no then
        give back {ok: no, error: vrb_label + " must be a boolean"}
    end
    give back {ok: yes, error: nothing}
end
to validate_report_count_field(vrc_record, vrc_name, vrc_label)
    if state_has_key(vrc_record, vrc_name) is no then
        give back {ok: yes, error: nothing}
    end
    set vrc_value to state_field(vrc_record, vrc_name, nothing)
    if is_finite_number(vrc_value) is no then
        give back {ok: no, error: vrc_label + " must be a finite number"}
    end
    if vrc_value < 0 then
        give back {ok: no, error: vrc_label + " must not be negative"}
    end
    give back {ok: yes, error: nothing}
end
to validate_report_fields(vrf_record, vrf_label)
    if is_record(vrf_record) is no then
        give back {ok: no, error: vrf_label + " must be an object"}
    end
    set vrf_text_names to ["name", "id", "key", "method", "url", "body", "error", "message", "path", "operator"]
    for each vrf_name in vrf_text_names
        set vrf_check to validate_report_text_field(vrf_record, vrf_name, vrf_label + " " + vrf_name, yes)
        if vrf_check.ok is no then
            give back vrf_check
        end
    end
    set vrf_bool_names to ["ok", "retried", "truncated", "skipped", "regressed", "changed", "dry_run", "empty", "fail_empty", "prefiltered"]
    for each vrf_name in vrf_bool_names
        set vrf_check to validate_report_bool_field(vrf_record, vrf_name, vrf_label + " " + vrf_name, yes)
        if vrf_check.ok is no then
            give back vrf_check
        end
    end
    for each vrf_name in ["passed", "failed"]
        if state_has_key(vrf_record, vrf_name) then
            set vrf_value to state_field(vrf_record, vrf_name, nothing)
            if vrf_value is not yes and vrf_value is not no then
                set vrf_count_check to validate_report_count_field(vrf_record, vrf_name, vrf_label + " " + vrf_name)
                if vrf_count_check.ok is no then
                    give back vrf_count_check
                end
            end
        end
    end
    set vrf_count_names to ["attempts", "retries", "retry_delay", "total_requests", "selected_requests", "passed_requests", "failed_requests", "skipped_requests", "not_run", "filtered_out", "limited_out", "scanned", "total_assertions", "passed_assertions", "failed_assertions", "retries_used", "batches", "concurrency", "max_failures", "unchanged", "original_bytes", "kept_bytes", "limit_bytes", "epoch", "version", "total_entries", "summarized_entries", "limit"]
    for each vrf_name in vrf_count_names
        set vrf_check to validate_report_count_field(vrf_record, vrf_name, vrf_label + " " + vrf_name)
        if vrf_check.ok is no then
            give back vrf_check
        end
    end
    give back {ok: yes, error: nothing}
end
to validate_status_entries(vse_list, vse_label)
    if is_list(vse_list) is no then
        give back {ok: no, error: vse_label + " must be a list"}
    end
    set vse_index to 0
    for each vse_item in vse_list
        if is_record(vse_item) is no then
            give back {ok: no, error: vse_label + " " + to_text(vse_index + 1) + " must be an object"}
        end
        set vse_check to validate_report_fields(vse_item, vse_label + " " + to_text(vse_index + 1))
        if vse_check.ok is no then
            give back vse_check
        end
        set vse_index to vse_index + 1
    end
    give back {ok: yes, error: nothing}
end
to validate_report_assertion(vra_assertion, vra_label)
    if is_record(vra_assertion) is no then
        give back {ok: no, error: vra_label + " must be an object"}
    end
    set vra_fields to validate_report_fields(vra_assertion, vra_label)
    if vra_fields.ok is no then
        give back vra_fields
    end
    give back {ok: yes, error: nothing}
end
to validate_report_entry(vre_entry, vre_label)
    if is_record(vre_entry) is no then
        give back {ok: no, error: vre_label + " must be an object"}
    end
    set vre_fields to validate_report_fields(vre_entry, vre_label)
    if vre_fields.ok is no then
        give back vre_fields
    end
    if state_has_key(vre_entry, "request") then
        set vre_request to state_field(vre_entry, "request", nothing)
        if vre_request is not nothing then
            if is_record(vre_request) is no then
                give back {ok: no, error: vre_label + " request must be an object"}
            end
            set vre_req_fields to validate_report_fields(vre_request, vre_label + " request")
            if vre_req_fields.ok is no then
                give back vre_req_fields
            end
        end
    end
    if state_has_key(vre_entry, "response") then
        set vre_response to state_field(vre_entry, "response", nothing)
        if vre_response is not nothing then
            if is_record(vre_response) is no then
                give back {ok: no, error: vre_label + " response must be an object"}
            end
            set vre_resp_fields to validate_report_fields(vre_response, vre_label + " response")
            if vre_resp_fields.ok is no then
                give back vre_resp_fields
            end
            if state_has_key(vre_response, "retry_errors") then
                set vre_errors to state_field(vre_response, "retry_errors", nothing)
                if vre_errors is not nothing then
                    if is_list(vre_errors) is no then
                        give back {ok: no, error: vre_label + " response retry_errors must be a list"}
                    end
                    for each vre_error in vre_errors
                        if is_text(vre_error) is no then
                            give back {ok: no, error: vre_label + " response retry_errors must contain text"}
                        end
                    end
                end
            end
        end
    end
    if state_has_key(vre_entry, "assertions") then
        set vre_assertions to state_field(vre_entry, "assertions", nothing)
        if vre_assertions is not nothing then
            if is_list(vre_assertions) is no then
                give back {ok: no, error: vre_label + " assertions must be a list"}
            end
            set vre_ai to 0
            for each vre_assertion in vre_assertions
                set vre_acheck to validate_report_assertion(vre_assertion, vre_label + " assertion " + to_text(vre_ai + 1))
                if vre_acheck.ok is no then
                    give back vre_acheck
                end
                set vre_ai to vre_ai + 1
            end
        end
    end
    if state_has_key(vre_entry, "request") then
        set vre_request2 to state_field(vre_entry, "request", nothing)
        if is_record(vre_request2) then
            if state_has_key(vre_request2, "assertions") then
                set vre_ra to state_field(vre_request2, "assertions", nothing)
                if vre_ra is not nothing then
                    if is_list(vre_ra) is no then
                        give back {ok: no, error: vre_label + " request assertions must be a list"}
                    end
                    set vre_rai to 0
                    for each vre_ra_item in vre_ra
                        set vre_ra_check to validate_report_assertion(vre_ra_item, vre_label + " request assertion " + to_text(vre_rai + 1))
                        if vre_ra_check.ok is no then
                            give back vre_ra_check
                        end
                        set vre_rai to vre_rai + 1
                    end
                end
            end
            if state_has_key(vre_request2, "tags") then
                set vre_rt to state_field(vre_request2, "tags", nothing)
                if vre_rt is not nothing then
                    if is_list(vre_rt) is no then
                        give back {ok: no, error: vre_label + " request tags must be a list"}
                    end
                    for each vre_tag in vre_rt
                        if is_text(vre_tag) is no then
                            give back {ok: no, error: vre_label + " request tags must contain text"}
                        end
                    end
                end
            end
        end
    end
    if state_has_key(vre_entry, "retry_errors") then
        set vre_entry_errors to state_field(vre_entry, "retry_errors", nothing)
        if vre_entry_errors is not nothing then
            if is_list(vre_entry_errors) is no then
                give back {ok: no, error: vre_label + " retry_errors must be a list"}
            end
            for each vre_entry_error in vre_entry_errors
                if is_text(vre_entry_error) is no then
                    give back {ok: no, error: vre_label + " retry_errors must contain text"}
                end
            end
        end
    end
    give back {ok: yes, error: nothing}
end
to validate_report_structure(vr_report)
    if is_record(vr_report) is no then
        give back {ok: no, error: "report is not a JSON object"}
    end
    set vr_depth to validate_report_depth(vr_report, 0)
    if vr_depth.ok is no then
        give back vr_depth
    end
    if is_text(as_record_get(vr_report, "name", "")) is no then
        give back {ok: no, error: "report name must be text"}
    end
    set vr_ok to as_record_get(vr_report, "ok", yes)
    if vr_ok is not yes and vr_ok is not no then
        give back {ok: no, error: "report ok must be a boolean"}
    end
    set vr_fields to validate_report_fields(vr_report, "report")
    if vr_fields.ok is no then
        give back vr_fields
    end
    set vr_requests to as_record_get(vr_report, "requests", [])
    if is_list(vr_requests) is no then
        give back {ok: no, error: "report requests must be a list"}
    end
    set vr_index to 0
    for each vr_entry in vr_requests
        set vr_entry_check to validate_report_entry(vr_entry, "report request " + to_text(vr_index + 1))
        if vr_entry_check.ok is no then
            give back vr_entry_check
        end
        set vr_index to vr_index + 1
    end
    if state_has_key(vr_report, "comparison") then
        set vr_comparison to state_field(vr_report, "comparison", nothing)
        if vr_comparison is not nothing then
            if is_record(vr_comparison) is no then
                give back {ok: no, error: "report comparison must be an object"}
            end
            set vr_cfields to validate_report_fields(vr_comparison, "report comparison")
            if vr_cfields.ok is no then
                give back vr_cfields
            end
            for each vr_cname in ["regressions", "fixed", "new", "removed"]
                if state_has_key(vr_comparison, vr_cname) then
                    set vr_clist to state_field(vr_comparison, vr_cname, [])
                    set vr_ccheck to validate_status_entries(vr_clist, "report comparison " + vr_cname)
                    if vr_ccheck.ok is no then
                        give back vr_ccheck
                    end
                end
            end
        end
    end
    give back {ok: yes, error: nothing}
end
to load_report(lr_path)
    set lr_loaded to read_text_file(lr_path)
    if lr_loaded.ok is no then
        give back {ok: no, report: nothing, error: lr_loaded.error}
    end
    set lr_parsed to nothing
    try
        set lr_parsed to json.parse(strip_bom(lr_loaded.text))
    catch error of Error lr_problem
        give back {ok: no, report: nothing, error: "cannot parse report JSON: " + as_text(lr_problem.message)}
    end
    if is_record(lr_parsed) is no then
        give back {ok: no, report: nothing, error: "report is not a JSON object"}
    end
    set lr_valid to validate_report_structure(lr_parsed)
    if lr_valid.ok is no then
        give back {ok: no, report: nothing, error: "report has an invalid structure: " + lr_valid.error}
    end
    give back {ok: yes, report: lr_parsed, error: nothing}
end
to quarantine(qt_path)
    if is_text(qt_path) is no then
        give back ""
    end
    if trim(qt_path) is "" then
        give back ""
    end
    set qt_safe to file_is_safe_regular(qt_path)
    if qt_safe.ok is no then
        give back ""
    end
    if qt_safe.exists is no then
        give back ""
    end
    set qt_backup to unique_sidecar(qt_path + ".corrupt", to_text(time.now().seconds))
    if qt_backup is "" then
        give back ""
    end
    set qt_backup_stat to path_lstat_or_nothing(qt_backup)
    if qt_backup_stat is not nothing then
        give back ""
    end
    try
        files.rename(qt_path, qt_backup)
    catch qt_error
        give back ""
    end
    set qt_after to file_is_safe_regular(qt_backup)
    if qt_after.ok is no or qt_after.exists is no then
        give back ""
    end
    give back qt_backup
end
to restore_report(rsr_path, rsr_report, rsr_label)
    set rsr_content to json.stringify(rsr_report) + "\n"
    give back atomic_write(rsr_path, rsr_content, rsr_label)
end
to recover_report(rr_path)
    if is_text(rr_path) is no then
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, error: "no report path given"}
    end
    if trim(rr_path) is "" then
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, error: "no report path given"}
    end
    set rr_backup_path to rr_path + BACKUP_SUFFIX
    if files.exists(rr_path) is no then
        if files.exists(rr_backup_path) is yes then
            set rr_backup_loaded to load_report(rr_backup_path)
            if rr_backup_loaded.ok is yes then
                set rr_restored to no
                set rr_restore to restore_report(rr_path, rr_backup_loaded.report, "report")
                if rr_restore.ok is yes then
                    set rr_restored to yes
                    give back {ok: yes, report: rr_backup_loaded.report, backup: "", backup_used: yes, recovered: no, restored: yes, fresh: no, error: "report missing; used backup"}
                end
                give back {ok: no, report: rr_backup_loaded.report, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, error: "report missing; used backup but could not restore primary: " + as_text(rr_restore.error)}
            end
        end
        give back {ok: no, report: nothing, backup: "", backup_used: no, recovered: no, restored: no, fresh: yes, error: "report not found: " + rr_path}
    end
    set rr_loaded to load_report(rr_path)
    if rr_loaded.ok is yes then
        give back {ok: yes, report: rr_loaded.report, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, error: nothing}
    end
    set rr_quarantined to quarantine(rr_path)
    set rr_backup_loaded to load_report(rr_backup_path)
    if rr_backup_loaded.ok is yes then
        set rr_restored to no
        set rr_restore to restore_report(rr_path, rr_backup_loaded.report, "report")
        if rr_restore.ok is yes then
            set rr_restored to yes
            give back {ok: yes, report: rr_backup_loaded.report, backup: rr_quarantined, backup_used: yes, recovered: yes, restored: yes, fresh: no, error: rr_loaded.error}
        end
        give back {ok: no, report: rr_backup_loaded.report, backup: rr_quarantined, backup_used: yes, recovered: yes, restored: no, fresh: no, error: as_text(rr_loaded.error) + "; could not restore primary: " + as_text(rr_restore.error)}
    end
    give back {ok: no, report: nothing, backup: rr_quarantined, backup_used: no, recovered: yes, restored: no, fresh: yes, error: rr_loaded.error}
end
to redact_query_value(rqv_part)
    if rqv_part is "" then
        give back ""
    end
    set rqv_equal to text.index_of(rqv_part, "=")
    if rqv_equal is nothing then
        give back rqv_part + "=REDACTED"
    end
    give back text.slice(rqv_part, 0, rqv_equal) + "=REDACTED"
end
to redact_query(rq_query)
    set rq_out to []
    for each rq_part in text.split(rq_query, "&")
        if rq_part is not "" then
            append("rq_out", redact_query_value(rq_part))
        end
    end
    give back join(rq_out, "&")
end
to redact_url(ru_url)
    if is_text(ru_url) is no then
        give back ru_url
    end
    set ru_value to ru_url
    set ru_fragment to text.index_of(ru_value, "#")
    if ru_fragment is not nothing then
        set ru_value to text.slice(ru_value, 0, ru_fragment)
    end
    set ru_query to ""
    set ru_mark to text.index_of(ru_value, "?")
    if ru_mark is not nothing then
        set ru_query to text.slice(ru_value, ru_mark + 1, length(ru_value) - ru_mark - 1)
        set ru_value to text.slice(ru_value, 0, ru_mark)
    end
    set ru_prefix to ""
    set ru_start to 0
    set ru_scheme to text.index_of(ru_value, "://")
    if ru_scheme is not nothing then
        set ru_prefix to text.slice(ru_value, 0, ru_scheme + 3)
        set ru_start to ru_scheme + 3
    end
    set ru_tail to text.slice(ru_value, ru_start, length(ru_value) - ru_start)
    set ru_slash to text.index_of(ru_tail, "/")
    set ru_authority_end to length(ru_value)
    if ru_slash is not nothing then
        set ru_authority_end to ru_start + ru_slash
    end
    set ru_authority to text.slice(ru_value, ru_start, ru_authority_end - ru_start)
    set ru_at to nothing
    set ru_i to 0
    while ru_i < length(ru_authority)
        if text.slice(ru_authority, ru_i, 1) is "@" then
            set ru_at to ru_i
        end
        set ru_i to ru_i + 1
    end
    if ru_at is not nothing then
        set ru_authority to text.slice(ru_authority, ru_at + 1, length(ru_authority) - ru_at - 1)
    end
    set ru_out to ru_prefix + ru_authority + text.slice(ru_value, ru_authority_end, length(ru_value) - ru_authority_end)
    if ru_query is not "" then
        set ru_out to ru_out + "?" + redact_query(ru_query)
    end
    give back ru_out
end
to is_url_scheme_char(ius_value)
    if is_text(ius_value) is no then
        give back no
    end
    if length(ius_value) is not 1 then
        give back no
    end
    if regex.is_match(ius_value, "^[A-Za-z]$") then
        give back yes
    end
    if ius_value is "+" or ius_value is "-" or ius_value is "." then
        give back yes
    end
    give back no
end
to is_url_token_delimiter(uit_value)
    if uit_value is " " or uit_value is "\n" or uit_value is "\r" or uit_value is "\t" then
        give back yes
    end
    if uit_value is "\"" or uit_value is "'" or uit_value is "<" or uit_value is ">" then
        give back yes
    end
    if uit_value is ")" or uit_value is "]" or uit_value is "}" or uit_value is "," or uit_value is ";" or uit_value is "`" then
        give back yes
    end
    give back no
end
to redact_sensitive_key(rsk_key)
    if is_text(rsk_key) is no then
        give back no
    end
    set rsk_lower to lowercase(trim(rsk_key))
    if rsk_lower is "password" or rsk_lower is "passwd" or rsk_lower is "pwd" or rsk_lower is "secret" or rsk_lower is "token" or rsk_lower is "apikey" or rsk_lower is "api_key" or rsk_lower is "api-key" then
        give back yes
    end
    if rsk_lower is "authorization" or rsk_lower is "proxy-authorization" or rsk_lower is "cookie" or rsk_lower is "set-cookie" or rsk_lower is "auth" or rsk_lower is "credential" or rsk_lower is "credentials" then
        give back yes
    end
    if rsk_lower is "x-api-key" or rsk_lower is "x-auth-token" or rsk_lower is "x-access-token" then
        give back yes
    end
    if contains(rsk_lower, "password") or contains(rsk_lower, "passwd") or contains(rsk_lower, "secret") or contains(rsk_lower, "token") or contains(rsk_lower, "apikey") or contains(rsk_lower, "api_key") or contains(rsk_lower, "api-key") or contains(rsk_lower, "credential") then
        give back yes
    end
    give back no
end
to redact_text(rt_text)
    if is_text(rt_text) is no then
        give back rt_text
    end
    set rt_out to rt_text
    set rt_search to 0
    while rt_search < length(rt_out)
        set rt_rel to text.index_of(text.slice(rt_out, rt_search, length(rt_out) - rt_search), "://")
        if rt_rel is nothing then
            break
        end
        set rt_mark to rt_search + rt_rel
        set rt_start to rt_mark
        while rt_start > 0
            if is_url_scheme_char(text.slice(rt_out, rt_start - 1, 1)) then
                set rt_start to rt_start - 1
            else
                break
            end
        end
        set rt_scheme to lowercase(text.slice(rt_out, rt_start, rt_mark - rt_start))
        if rt_scheme is not "http" and rt_scheme is not "https" then
            set rt_search to rt_mark + 3
        else
            set rt_end to rt_mark + 3
            set rt_brackets to 0
            while rt_end < length(rt_out)
                set rt_char to text.slice(rt_out, rt_end, 1)
                if rt_char is "[" then
                    set rt_brackets to rt_brackets + 1
                else if rt_char is "]" then
                    if rt_brackets > 0 then
                        set rt_brackets to rt_brackets - 1
                    else
                        break
                    end
                else if is_url_token_delimiter(rt_char) then
                    break
                end
                set rt_end to rt_end + 1
            end
            set rt_token to text.slice(rt_out, rt_start, rt_end - rt_start)
            set rt_replacement to redact_url(rt_token)
            set rt_out to text.slice(rt_out, 0, rt_start) + rt_replacement + text.slice(rt_out, rt_end, length(rt_out) - rt_end)
            set rt_search to rt_start + length(rt_replacement)
        end
    end
    set rt_out to regex.replace(rt_out, "(?i)\\b(Bearer|Basic)\\s+[A-Za-z0-9._~+/=-]+", "$1 REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b(Proxy-Authorization|Authorization)\\s*:\\s*[^\\r\\n]+", "$1: REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b(Set-Cookie|Cookie)\\s*:\\s*[^\\r\\n]+", "$1: REDACTED")
    set rt_quoted to "(?i)\"(access[_-]?token|refresh[_-]?token|client[_-]?secret|private[_-]?key|x-api-key|x-auth-token|x-access-token|authorization|proxy-authorization|set-cookie|cookie|password|passwd|pwd|secret|token|api[_-]?key|apikey|credential)\"\\s*:\\s*\"(?:[^\"\\\\]|\\\\.)*\""
    set rt_quoted_replacement to "\"$1\":\"REDACTED\""
    set rt_out to regex.replace(rt_out, rt_quoted, rt_quoted_replacement)
    set rt_quoted_num to "(?i)\"(access[_-]?token|refresh[_-]?token|client[_-]?secret|private[_-]?key|x-api-key|x-auth-token|x-access-token|authorization|proxy-authorization|set-cookie|cookie|password|passwd|pwd|secret|token|api[_-]?key|apikey|credential)\"\\s*:\\s*(?:true|false|null|-?[0-9][0-9.eE+-]*)"
    set rt_out to regex.replace(rt_out, rt_quoted_num, rt_quoted_replacement)
    set rt_plain_keys to "(access[_-]?token|refresh[_-]?token|client[_-]?secret|private[_-]?key|x-api-key|x-auth-token|x-access-token|authorization|proxy-authorization|set-cookie|cookie|password|passwd|pwd|secret|token|api[_-]?key|apikey|credential)"
    set rt_out to regex.replace(rt_out, "(?i)\\b" + rt_plain_keys + "\\b\\s*=\\s*[^\\s&;,\"'<>]+", "$1=REDACTED")
    set rt_out to regex.replace(rt_out, "(?i)\\b" + rt_plain_keys + "\\b\\s*:\\s*[^\\s&;,\"'<>]+", "$1: REDACTED")
    give back rt_out
end
to redact_value_bounded(rvb_value, rvb_max_depth, rvb_max_nodes)
    set rvb_tasks to collections.deque()
    set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_value, depth: 0})
    set rvb_results to collections.deque()
    set rvb_count to 0
    while length(rvb_tasks) > 0
        set rvb_pop to collections.pop_right(rvb_tasks)
        set rvb_tasks to rvb_pop.deque
        set rvb_task to rvb_pop.value
        if rvb_task.kind is "visit" then
            if rvb_task.depth > rvb_max_depth then
                give back {ok: no, value: nothing, error: "redaction depth limit exceeded"}
            end
            if rvb_count >= rvb_max_nodes then
                give back {ok: no, value: nothing, error: "redaction node limit exceeded"}
            end
            set rvb_count to rvb_count + 1
            set rvb_val to rvb_task.value
            if is_text(rvb_val) then
                set rvb_results to collections.push_right(rvb_results, redact_text(rvb_val))
            else if is_record(rvb_val) then
                set rvb_keys to keys(rvb_val)
                set rvb_tasks to collections.push_right(rvb_tasks, {kind: "build_record", keys: rvb_keys, count: length(rvb_keys)})
                for each rvb_key in rvb_keys
                    set rvb_raw to collections.field(rvb_val, rvb_key)
                    if redact_sensitive_key(rvb_key) is yes then
                        set rvb_secret to "REDACTED"
                        if rvb_raw is nothing then
                            set rvb_secret to nothing
                        end
                        set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_secret, depth: rvb_task.depth + 1})
                    else
                        set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_raw, depth: rvb_task.depth + 1})
                    end
                end
            else if is_list(rvb_val) then
                set rvb_tasks to collections.push_right(rvb_tasks, {kind: "build_list", count: length(rvb_val)})
                for each rvb_item in rvb_val
                    set rvb_tasks to collections.push_right(rvb_tasks, {kind: "visit", value: rvb_item, depth: rvb_task.depth + 1})
                end
            else
                set rvb_results to collections.push_right(rvb_results, rvb_val)
            end
        else if rvb_task.kind is "build_record" then
            set rvb_values to []
            set rvb_i to 0
            while rvb_i < rvb_task.count
                set rvb_rp to collections.pop_right(rvb_results)
                set rvb_results to rvb_rp.deque
                set rvb_values to push(rvb_values, rvb_rp.value)
                set rvb_i to rvb_i + 1
            end
            set rvb_out to nothing
            try
                set rvb_out to collections.namedtuple(rvb_task.keys, rvb_values)
            catch rvb_named_error
                give back {ok: no, value: nothing, error: "cannot rebuild record during redaction"}
            end
            if is_record(rvb_out) is no then
                give back {ok: no, value: nothing, error: "cannot rebuild record during redaction"}
            end
            set rvb_results to collections.push_right(rvb_results, rvb_out)
        else if rvb_task.kind is "build_list" then
            set rvb_list to []
            set rvb_j to 0
            while rvb_j < rvb_task.count
                set rvb_rp2 to collections.pop_right(rvb_results)
                set rvb_results to rvb_rp2.deque
                set rvb_list to push(rvb_list, rvb_rp2.value)
                set rvb_j to rvb_j + 1
            end
            set rvb_results to collections.push_right(rvb_results, rvb_list)
        end
    end
    if length(rvb_results) is not 1 then
        give back {ok: no, value: nothing, error: "redaction failed"}
    end
    set rvb_final to collections.pop_right(rvb_results)
    give back {ok: yes, value: rvb_final.value, error: nothing}
end
to redact_record_limited(rrl_record)
    if is_record(rrl_record) is no then
        give back {ok: no, value: nothing, error: "value is not an object"}
    end
    set rrl_result to redact_value_bounded(rrl_record, MAX_REDACT_DEPTH, MAX_REDACT_NODES)
    if rrl_result.ok is no then
        give back {ok: no, value: nothing, error: rrl_result.error}
    end
    if is_record(rrl_result.value) is no then
        give back {ok: no, value: nothing, error: "redacted value is not an object"}
    end
    give back {ok: yes, value: rrl_result.value, error: nothing}
end
to redact_request_like(rrl_record)
    if is_record(rrl_record) is no then
        give back nothing
    end
    set rrl_safe to redact_record_limited(rrl_record)
    if rrl_safe.ok is no then
        give back {redacted: yes, redaction_error: rrl_safe.error}
    end
    give back rrl_safe.value
end
to redact_status_list(rsl_list)
    set rsl_out to []
    if is_list(rsl_list) is no then
        give back rsl_out
    end
    for each rsl_item in rsl_list
        append("rsl_out", redact_request_like(rsl_item))
    end
    give back rsl_out
end
to redact_report(rp_report)
    if is_record(rp_report) is no then
        give back rp_report
    end
    set rp_safe to redact_record_limited(rp_report)
    if rp_safe.ok is no then
        set rp_shell_name to ""
        if is_text(as_record_get(rp_report, "name", "")) is yes then
            set rp_shell_name to redact_text(as_record_get(rp_report, "name", ""))
        end
        give back {name: rp_shell_name, requests: [], ok: no, redaction_error: rp_safe.error}
    end
    give back rp_safe.value
end
to redact_suite(rs_suite)
    if is_record(rs_suite) is no then
        give back rs_suite
    end
    set rs_safe to redact_record_limited(rs_suite)
    if rs_safe.ok is no then
        set rs_shell_name to ""
        if is_text(as_record_get(rs_suite, "name", "")) is yes then
            set rs_shell_name to redact_text(as_record_get(rs_suite, "name", ""))
        end
        give back {name: rs_shell_name, requests: [], redaction_error: rs_safe.error}
    end
    give back rs_safe.value
end
to redact_history_summary(rhs_summary)
    if is_record(rhs_summary) is no then
        give back rhs_summary
    end
    set rhs_safe to redact_record_limited(rhs_summary)
    if rhs_safe.ok is no then
        give back {redaction_error: rhs_safe.error}
    end
    give back rhs_safe.value
end
to redact_history_entry(rhe_entry)
    if is_record(rhe_entry) is no then
        give back rhe_entry
    end
    set rhe_safe to redact_record_limited(rhe_entry)
    if rhe_safe.ok is no then
        give back {redacted: yes, redaction_error: rhe_safe.error}
    end
    give back rhe_safe.value
end
to request_identity(ri_entry, ri_index)
    set ri_request to as_record_get(ri_entry, "request", {})
    set ri_id to as_text(as_record_get(ri_entry, "id", ""))
    if ri_id is "" then
        set ri_id to as_text(as_record_get(ri_request, "id", ""))
    end
    if ri_id is not "" then
        give back "id:" + ri_id
    end
    set ri_name to as_text(as_record_get(ri_entry, "name", ""))
    if ri_name is "" then
        set ri_name to as_text(as_record_get(ri_request, "name", ""))
    end
    set ri_method to as_text(as_record_get(ri_request, "method", ""))
    set ri_url to as_text(as_record_get(ri_request, "url", ""))
    if ri_name is "" and ri_method is "" and ri_url is "" then
        give back "request " + to_text(ri_index + 1)
    end
    if ri_name is "" then
        set ri_name to ri_method + " " + ri_url
    end
    give back ri_name + "|" + ri_method + "|" + ri_url
end
to request_statuses(rqs_report)
    set rqs_statuses to []
    if is_record(rqs_report) is no then
        give back rqs_statuses
    end
    set rqs_raw to as_record_get(rqs_report, "requests", [])
    if is_list(rqs_raw) is no then
        give back rqs_statuses
    end
    set rqs_occurrences to as_map_new()
    set rqs_index to 0
    for each rqs_entry in rqs_raw
        set rqs_name to as_text(as_record_get(rqs_entry, "name", ""))
        if rqs_name is "" then
            set rqs_name to "request " + to_text(rqs_index + 1)
        end
        set rqs_identity to request_identity(rqs_entry, rqs_index)
        set rqs_occurrence to as_map_get(rqs_occurrences, rqs_identity, 0) + 1
        set rqs_occurrences to as_map_put(rqs_occurrences, rqs_identity, rqs_occurrence)
        set rqs_key to rqs_identity + "#" + to_text(rqs_occurrence)
        set rqs_ok to as_record_get(rqs_entry, "ok", no)
        set rqs_passed to as_record_get(rqs_entry, "passed", 0)
        set rqs_failed to as_record_get(rqs_entry, "failed", 0)
        set rqs_attempts to as_record_get(rqs_entry, "attempts", 1)
        set rqs_skipped to as_record_get(rqs_entry, "skipped", no)
        append("rqs_statuses", {key: rqs_key, name: rqs_name, ok: rqs_ok, passed: rqs_passed, failed: rqs_failed, attempts: rqs_attempts, skipped: rqs_skipped})
        set rqs_index to rqs_index + 1
    end
    give back rqs_statuses
end
to history_entry(hie_report, hie_epoch)
    set hie_statuses to request_statuses(hie_report)
    set hie_records to []
    for each hie_status in hie_statuses
        append("hie_records", {key: hie_status.key, name: hie_status.name, ok: hie_status.ok, passed: hie_status.passed, failed: hie_status.failed, attempts: hie_status.attempts, skipped: hie_status.skipped})
    end
    set hie_regressed to no
    if as_record_get(as_record_get(hie_report, "comparison", nothing), "regressed", no) is yes then
        set hie_regressed to yes
    end
    if as_record_get(hie_report, "regressed", no) is yes then
        set hie_regressed to yes
    end
    give back {version: STATE_VERSION, epoch: hie_epoch, name: as_record_get(hie_report, "name", "api_tester"), ok: as_record_get(hie_report, "ok", no), regressed: hie_regressed, dry_run: as_record_get(hie_report, "dry_run", no), filtered_out: as_record_get(hie_report, "filtered_out", 0), not_run: as_record_get(hie_report, "not_run", 0), total_requests: as_record_get(hie_report, "total_requests", 0), passed_requests: as_record_get(hie_report, "passed_requests", 0), failed_requests: as_record_get(hie_report, "failed_requests", 0), total_assertions: as_record_get(hie_report, "total_assertions", 0), passed_assertions: as_record_get(hie_report, "passed_assertions", 0), failed_assertions: as_record_get(hie_report, "failed_assertions", 0), requests: hie_records}
end
to read_process_env(rpe_name)
    if is_text(rpe_name) is no or rpe_name is "" then
        give back ""
    end
    try
        set rpe_raw to files.read("/proc/self/environ")
        for each rpe_entry in text.split(rpe_raw, "\u0000")
            if starts_with(rpe_entry, rpe_name + "=") then
                give back text.slice(rpe_entry, length(rpe_name) + 1, length(rpe_entry) - length(rpe_name) - 1)
            end
        end
    catch rpe_error
        give back ""
    end
    give back ""
end
to history_checksum_key()
    give back trim(read_process_env("API_TESTER_HISTORY_KEY"))
end
to history_checksum(hc_body)
    set hc_key to history_checksum_key()
    if hc_key is "" then
        give back hash_sha256(hc_body)
    end
    give back hash_sha256(hc_key + "\n" + hc_body)
end
to constant_time_equal(cte_left, cte_right)
    if is_text(cte_left) is no or is_text(cte_right) is no then
        give back no
    end
    if length(cte_left) is not length(cte_right) then
        give back no
    end
    set cte_difference to 0
    set cte_i to 0
    while cte_i < length(cte_left)
        if text.slice(cte_left, cte_i, 1) is not text.slice(cte_right, cte_i, 1) then
            set cte_difference to 1
        end
        set cte_i to cte_i + 1
    end
    give back cte_difference is 0
end
to history_checksum_matches(hcm_body, hcm_checksum)
    set hcm_key to history_checksum_key()
    if hcm_key is "" then
        give back constant_time_equal(hash_sha256(hcm_body), hcm_checksum)
    end
    give back constant_time_equal(hash_sha256(hcm_key + "\n" + hcm_body), hcm_checksum)
end
to encode_history_line(ehl_entry)
    set ehl_body to json.stringify(ehl_entry)
    give back history_checksum(ehl_body) + " " + ehl_body
end
to history_text_stats(hts_text)
    set hts_count to 0
    set hts_oversized to 0
    for each hts_line in text.split(strip_bom(hts_text), "\n")
        set hts_line to text.replace(hts_line, "\r", "")
        if trim(hts_line) is not "" then
            set hts_count to hts_count + 1
            if length(bytes.from_text(hts_line)) > MAX_HISTORY_LINE_BYTES then
                set hts_oversized to hts_oversized + 1
            end
        end
    end
    set hts_too_many to no
    if hts_count > MAX_HISTORY_FILE_LINES then
        set hts_too_many to yes
    end
    give back {ok: yes, count: hts_count, oversized: hts_oversized, too_many: hts_too_many, error: nothing}
end
to parse_history_text(pht_text)
    set pht_entries to []
    set pht_invalid to 0
    set pht_normalized to strip_bom(pht_text)
    for each pht_line in text.split(pht_normalized, "\n")
        set pht_line to text.replace(pht_line, "\r", "")
        if trim(pht_line) is not "" then
            if length(bytes.from_text(pht_line)) > MAX_HISTORY_LINE_BYTES then
                set pht_invalid to pht_invalid + 1
            else
                set pht_separator to text.index_of(pht_line, " ")
                if pht_separator is nothing then
                    set pht_invalid to pht_invalid + 1
                else if pht_separator < 1 then
                    set pht_invalid to pht_invalid + 1
                else
                    set pht_checksum to text.slice(pht_line, 0, pht_separator)
                    set pht_body to text.slice(pht_line, pht_separator + 1, length(pht_line) - pht_separator - 1)
                    if history_checksum_matches(pht_body, pht_checksum) is no then
                        set pht_invalid to pht_invalid + 1
                    else
                        set pht_parsed to nothing
                        try
                            set pht_parsed to json.parse(pht_body)
                        catch pht_error
                            set pht_parsed to nothing
                        end
                        if is_record(pht_parsed) then
                            append("pht_entries", pht_parsed)
                        else
                            set pht_invalid to pht_invalid + 1
                        end
                    end
                end
            end
        end
    end
    give back {entries: pht_entries, invalid: pht_invalid, valid: length(pht_entries)}
end
to verify_history(vh_path)
    if is_text(vh_path) is no then
        give back {ok: no, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: no, error: "no history path given"}
    end
    if trim(vh_path) is "" then
        give back {ok: no, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: no, error: "no history path given"}
    end
    if files.exists(vh_path) is no then
        give back {ok: yes, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: yes, error: nothing}
    end
    set vh_loaded to read_text_file_limited(vh_path, MAX_HISTORY_READ_BYTES)
    if vh_loaded.ok is no then
        give back {ok: no, valid: 0, invalid: 0, count: 0, size: 0, oversized: 0, too_many: no, fresh: no, error: vh_loaded.error}
    end
    set vh_stats to history_text_stats(vh_loaded.text)
    set vh_parsed to parse_history_text(vh_loaded.text)
    set vh_ok to yes
    set vh_error to nothing
    if vh_parsed.invalid > 0 or vh_stats.oversized > 0 or vh_stats.too_many is yes then
        set vh_ok to no
        set vh_error to "history failed verification: " + to_text(vh_parsed.invalid) + " invalid line(s), " + to_text(vh_stats.oversized) + " oversized line(s), " + to_text(vh_stats.count) + " total line(s)"
    end
    give back {ok: vh_ok, valid: vh_parsed.valid, invalid: vh_parsed.invalid, count: vh_stats.count, size: length(bytes.from_text(vh_loaded.text)), oversized: vh_stats.oversized, too_many: vh_stats.too_many, fresh: no, error: vh_error}
end
to history_snapshot(hs_path)
    if is_text(hs_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: no, error: "no history path given"}
    end
    if trim(hs_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: no, error: "no history path given"}
    end
    if files.exists(hs_path) is no then
        give back {ok: yes, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: yes, error: nothing}
    end
    set hs_loaded to read_text_file_limited(hs_path, MAX_HISTORY_READ_BYTES)
    if hs_loaded.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, fresh: no, error: hs_loaded.error}
    end
    set hs_stats to history_text_stats(hs_loaded.text)
    set hs_parsed to parse_history_text(hs_loaded.text)
    give back {ok: yes, entries: hs_parsed.entries, valid: hs_parsed.valid, invalid: hs_parsed.invalid, count: hs_stats.count, size: length(bytes.from_text(hs_loaded.text)), fresh: no, error: nothing}
end
to history_bounded_entries(hbe_entries)
    set hbe_lines to []
    if is_list(hbe_entries) is no then
        give back []
    end
    for each hbe_entry in hbe_entries
        append("hbe_lines", encode_history_line(hbe_entry))
    end
    set hbe_start to 0
    if length(hbe_lines) > MAX_HISTORY_FILE_LINES then
        set hbe_start to length(hbe_lines) - MAX_HISTORY_FILE_LINES
    end
    set hbe_total to 0
    set hbe_i to hbe_start
    while hbe_i < length(hbe_lines)
        set hbe_total to hbe_total + length(bytes.from_text(hbe_lines[hbe_i]))
        set hbe_i to hbe_i + 1
    end
    if length(hbe_lines) - hbe_start > 0 then
        set hbe_total to hbe_total + length(hbe_lines) - hbe_start - 1 + 1
    end
    while hbe_total > MAX_STATE_FILE_BYTES and hbe_start < length(hbe_lines) - 1
        set hbe_total to hbe_total - length(bytes.from_text(hbe_lines[hbe_start])) - 1
        set hbe_start to hbe_start + 1
    end
    give back as_list_slice(hbe_entries, hbe_start, length(hbe_entries) - hbe_start)
end
to history_lines_content(hlc_entries)
    set hlc_kept to history_bounded_entries(hlc_entries)
    set hlc_lines to []
    for each hlc_entry in hlc_kept
        append("hlc_lines", encode_history_line(hlc_entry))
    end
    if length(hlc_lines) is 0 then
        give back ""
    end
    give back join(hlc_lines, "\n") + "\n"
end
to recover_history(rh_path)
    if is_text(rh_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: "no history path given"}
    end
    if trim(rh_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: "no history path given"}
    end
    set rh_backup_path to rh_path + BACKUP_SUFFIX
    if files.exists(rh_path) is no then
        if files.exists(rh_backup_path) is no then
            give back {ok: yes, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: yes, repaired: 0, error: nothing}
        end
        set rh_backup to history_snapshot(rh_backup_path)
        if rh_backup.ok is no then
            give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: rh_backup.error}
        end
        if rh_backup.invalid > 0 and length(rh_backup.entries) is 0 then
            give back {ok: no, entries: [], valid: 0, invalid: rh_backup.invalid, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: "history is missing and its backup is corrupt"}
        end
        set rh_kept to history_bounded_entries(rh_backup.entries)
        set rh_content to history_lines_content(rh_kept)
        set rh_restore to atomic_write(rh_path, rh_content, "history")
        if rh_restore.ok is no then
            give back {ok: no, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: "history is missing; could not restore backup: " + as_text(rh_restore.error)}
        end
        set rh_repaired to rh_backup.invalid + rh_backup.valid - length(rh_kept)
        give back {ok: yes, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: "", backup_used: yes, recovered: rh_backup.invalid > 0, restored: yes, fresh: no, repaired: rh_repaired, error: "history missing; used backup"}
    end
    set rh_primary to history_snapshot(rh_path)
    if rh_primary.ok is no then
        if files.exists(rh_backup_path) is no then
            give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: rh_primary.error}
        end
        set rh_backup to history_snapshot(rh_backup_path)
        if rh_backup.ok is no or (rh_backup.invalid > 0 and length(rh_backup.entries) is 0) then
            give back {ok: no, entries: [], valid: 0, invalid: 0, backup: "", backup_used: yes, recovered: no, restored: no, fresh: no, repaired: 0, error: rh_primary.error}
        end
        set rh_kept to history_bounded_entries(rh_backup.entries)
        set rh_quarantined to quarantine(rh_path)
        set rh_restore to atomic_write(rh_path, history_lines_content(rh_kept), "history")
        if rh_restore.ok is no then
            give back {ok: no, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: rh_quarantined, backup_used: yes, recovered: yes, restored: no, fresh: no, repaired: 0, error: "could not restore history backup: " + as_text(rh_restore.error)}
        end
        set rh_repaired to rh_backup.invalid + rh_backup.valid - length(rh_kept)
        give back {ok: yes, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: rh_quarantined, backup_used: yes, recovered: yes, restored: yes, fresh: no, repaired: rh_repaired, error: rh_primary.error}
    end
    if rh_primary.invalid is 0 then
        give back {ok: yes, entries: rh_primary.entries, valid: rh_primary.valid, invalid: 0, backup: "", backup_used: no, recovered: no, restored: no, fresh: no, repaired: 0, error: nothing}
    end
    if rh_primary.valid is 0 and files.exists(rh_backup_path) is yes then
        set rh_backup to history_snapshot(rh_backup_path)
        if rh_backup.ok is yes and length(rh_backup.entries) > 0 then
            set rh_kept to history_bounded_entries(rh_backup.entries)
            set rh_quarantined to quarantine(rh_path)
            set rh_restore to atomic_write(rh_path, history_lines_content(rh_kept), "history")
            if rh_restore.ok is yes then
                set rh_repaired to rh_primary.invalid + rh_backup.invalid + rh_backup.valid - length(rh_kept)
                give back {ok: yes, entries: rh_kept, valid: length(rh_kept), invalid: 0, backup: rh_quarantined, backup_used: yes, recovered: yes, restored: yes, fresh: no, repaired: rh_repaired, error: "history was corrupt; used backup"}
            end
        end
    end
    give back {ok: yes, entries: rh_primary.entries, valid: rh_primary.valid, invalid: rh_primary.invalid, backup: "", backup_used: no, recovered: rh_primary.invalid > 0, restored: no, fresh: no, repaired: rh_primary.invalid, error: nothing}
end
to load_history(lh_path)
    if is_text(lh_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if trim(lh_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if files.exists(lh_path) is no then
        set lh_recovery to recover_history(lh_path)
        if lh_recovery.ok is no then
            give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: lh_recovery.error}
        end
        if lh_recovery.fresh is yes then
            give back {ok: yes, entries: [], valid: 0, invalid: 0, recovered: no, fresh: yes, error: nothing}
        end
        set lh_recovered_flag to no
        if lh_recovery.recovered is yes or lh_recovery.restored is yes then
            set lh_recovered_flag to yes
        end
        give back {ok: yes, entries: lh_recovery.entries, valid: lh_recovery.valid, invalid: lh_recovery.invalid, recovered: lh_recovered_flag, fresh: no, error: nothing}
    end
    set lh_loaded to read_text_file_limited(lh_path, MAX_HISTORY_READ_BYTES)
    if lh_loaded.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, recovered: no, fresh: no, error: lh_loaded.error}
    end
    set lh_stats to history_text_stats(lh_loaded.text)
    if lh_stats.too_many is yes then
        give back {ok: no, entries: [], valid: 0, invalid: lh_stats.oversized, recovered: no, fresh: no, error: "history has too many entries: " + to_text(lh_stats.count)}
    end
    set lh_parsed to parse_history_text(lh_loaded.text)
    set lh_recovered to no
    if lh_parsed.invalid > 0 then
        set lh_recovered to yes
    end
    if lh_parsed.valid is 0 and lh_parsed.invalid > 0 then
        set lh_recovery to recover_history(lh_path)
        if lh_recovery.ok is yes and length(lh_recovery.entries) > 0 then
            give back {ok: yes, entries: lh_recovery.entries, valid: lh_recovery.valid, invalid: 0, recovered: yes, fresh: no, error: nothing}
        end
    end
    give back {ok: yes, entries: lh_parsed.entries, valid: lh_parsed.valid, invalid: lh_parsed.invalid, recovered: lh_recovered, fresh: no, error: nothing}
end
to history_content(hc_entries)
    set hc_lines to []
    if is_list(hc_entries) is no then
        give back ""
    end
    for each hc_entry in hc_entries
        append("hc_lines", encode_history_line(hc_entry))
    end
    if length(hc_lines) is 0 then
        give back ""
    end
    give back join(hc_lines, "\n") + "\n"
end
to history_plan(hp_entries, hp_limit)
    set hp_lines to []
    set hp_sizes to []
    set hp_entries_safe to []
    if is_list(hp_entries) then
        set hp_entries_safe to hp_entries
    end
    for each hp_entry in hp_entries_safe
        set hp_line to encode_history_line(hp_entry)
        append("hp_lines", hp_line)
        append("hp_sizes", length(bytes.from_text(hp_line)))
    end
    set hp_wanted_limit to 0
    if is_number(hp_limit) then
        set hp_wanted_limit to math.floor(hp_limit)
    end
    set hp_start to 0
    if hp_wanted_limit > 0 and length(hp_lines) > hp_wanted_limit then
        set hp_start to length(hp_lines) - hp_wanted_limit
    end
    set hp_total to 0
    set hp_i to hp_start
    while hp_i < length(hp_lines)
        set hp_total to hp_total + hp_sizes[hp_i]
        set hp_i to hp_i + 1
    end
    if length(hp_lines) - hp_start > 0 then
        set hp_total to hp_total + length(hp_lines) - hp_start - 1 + 1
    end
    while hp_total > MAX_STATE_FILE_BYTES and hp_start < length(hp_lines) - 1
        set hp_total to hp_total - hp_sizes[hp_start] - 1
        set hp_start to hp_start + 1
    end
    set hp_kept_entries to as_list_slice(hp_entries_safe, hp_start, length(hp_entries_safe) - hp_start)
    set hp_kept_lines to as_list_slice(hp_lines, hp_start, length(hp_lines) - hp_start)
    set hp_content to ""
    if length(hp_kept_lines) > 0 then
        set hp_content to join(hp_kept_lines, "\n") + "\n"
    end
    set hp_ok to yes
    if hp_total > MAX_STATE_FILE_BYTES then
        set hp_ok to no
    end
    give back {ok: hp_ok, entries: hp_kept_entries, content: hp_content, dropped: hp_start, bytes: hp_total}
end
to pid_alive(pa_pid)
    set pa_number to as_number_or(pa_pid, 0)
    if pa_number <= 0 then
        give back no
    end
    give back files.exists("/proc/" + to_text(pa_number))
end
to parse_lock_text(plt_text)
    set plt_parsed to nothing
    try
        set plt_parsed to json.parse(trim(plt_text))
    catch plt_error
        give back {ok: no, owner: nothing, error: "lock is not valid JSON"}
    end
    if is_record(plt_parsed) is no then
        give back {ok: no, owner: nothing, error: "lock payload is not an object"}
    end
    give back {ok: yes, owner: plt_parsed, error: nothing}
end
to read_lock(rl_path)
    set rl_loaded to read_text_file_limited(rl_path, 65536)
    if rl_loaded.ok is no then
        give back {ok: no, owner: nothing, error: rl_loaded.error}
    end
    give back parse_lock_text(rl_loaded.text)
end
to lock_pid_parse(lpp_owner)
    if is_record(lpp_owner) is no then
        give back {ok: no, value: 0}
    end
    if state_has_key(lpp_owner, "pid") is no then
        give back {ok: no, value: 0}
    end
    set lpp_raw to state_field(lpp_owner, "pid", nothing)
    if is_finite_number(lpp_raw) is no then
        give back {ok: no, value: 0}
    end
    set lpp_floor to math.floor(lpp_raw)
    if lpp_floor < 0 then
        give back {ok: no, value: 0}
    end
    give back {ok: yes, value: lpp_floor}
end
to verify_created_lock(vcl_path)
    set vcl_stat to path_lstat_or_nothing(vcl_path)
    if vcl_stat is nothing then
        give back {ok: no, error: "lock file missing after creation: " + vcl_path}
    end
    if vcl_stat.is_symlink is yes or vcl_stat.kind is not "file" then
        give back {ok: no, error: "refusing unsafe lock path: " + vcl_path}
    end
    if is_finite_number(vcl_stat.size) is no or vcl_stat.size < 0 then
        give back {ok: no, error: "cannot verify lock file metadata: " + vcl_path}
    end
    give back {ok: yes, error: nothing}
end
to restore_lock_quarantine(rlq_path, rlq_quarantine)
    set rlq_stat to path_lstat_or_nothing(rlq_path)
    if rlq_stat is nothing then
        try
            files.rename(rlq_quarantine, rlq_path)
            give back yes
        catch rlq_error
            as_remove_quiet(rlq_quarantine)
            give back no
        end
    end
    as_remove_quiet(rlq_quarantine)
    give back no
end
to takeover_lock(tk_path, tk_old_text, tk_payload_text)
    set tk_quarantine to unique_sidecar(tk_path + ".stale", tk_old_text + "\n" + tk_payload_text)
    if tk_quarantine is "" then
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "cannot choose a stale lock quarantine path"}
    end
    try
        files.rename(tk_path, tk_quarantine)
    catch tk_rename_error
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "cannot quarantine stale lock: " + to_text(tk_rename_error)}
    end
    set tk_qsafe to file_is_safe_regular(tk_quarantine)
    if tk_qsafe.ok is no or tk_qsafe.exists is no then
        restore_lock_quarantine(tk_path, tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "stale lock changed during takeover"}
    end
    set tk_qloaded to read_text_file_limited(tk_quarantine, 65536)
    if tk_qloaded.ok is no then
        restore_lock_quarantine(tk_path, tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "cannot verify quarantined stale lock"}
    end
    if tk_qloaded.text is not tk_old_text then
        restore_lock_quarantine(tk_path, tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "stale lock changed during takeover"}
    end
    set tk_created to no
    try
        if files.create_exclusive(tk_path, tk_payload_text) is yes then
            set tk_created to yes
        end
    catch tk_create_error
        set tk_created to no
    end
    if tk_created is no then
        as_remove_quiet(tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "another api_tester run acquired the lock during takeover"}
    end
    set tk_verify to verify_created_lock(tk_path)
    if tk_verify.ok is no then
        as_remove_quiet(tk_path)
        as_remove_quiet(tk_quarantine)
        give back {ok: no, acquired: no, stale: yes, owner: nothing, error: tk_verify.error}
    end
    as_remove_quiet(tk_quarantine)
    give back {ok: yes, acquired: yes, stale: yes, owner: nothing, error: nothing}
end
to acquire_lock(al_path, al_pid)
    if is_text(al_path) is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no lock path given"}
    end
    if trim(al_path) is "" then
        give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no lock path given"}
    end
    set al_pid_norm to 0
    set al_pid_num to as_number_or(al_pid, 0)
    if is_finite_number(al_pid_num) is yes then
        if al_pid_num > 0 then
            set al_pid_norm to math.floor(al_pid_num)
        end
    end
    set al_payload to {pid: al_pid_norm, started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), app: "api_tester", version: "0.2.0"}
    set al_payload_text to json.stringify(al_payload) + "\n"
    set al_stale to no
    set al_attempt to 0
    set al_create_problem to ""
    while al_attempt < 4
        set al_created to no
        try
            if files.create_exclusive(al_path, al_payload_text) is yes then
                set al_created to yes
            end
        catch al_create_error
            set al_create_problem to to_text(al_create_error)
            set al_created to no
        end
        if al_created is yes then
            set al_verified to verify_created_lock(al_path)
            if al_verified.ok is no then
                as_remove_quiet(al_path)
                give back {ok: no, acquired: no, stale: no, owner: al_payload, error: al_verified.error}
            end
            give back {ok: yes, acquired: yes, stale: no, owner: al_payload, error: nothing}
        end
        set al_stat to path_lstat_or_nothing(al_path)
        if al_stat is nothing then
            set al_attempt to al_attempt + 1
        else if al_stat.is_symlink is yes or al_stat.kind is not "file" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "refusing unsafe lock path: " + al_path}
        else
            set al_loaded to read_text_file_limited(al_path, 65536)
            if al_loaded.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: nothing, error: al_loaded.error}
            end
            set al_parsed to parse_lock_text(al_loaded.text)
            if al_parsed.ok is no then
                set al_stale to yes
                set al_takeover to takeover_lock(al_path, al_loaded.text, al_payload_text)
                if al_takeover.ok is yes then
                    give back {ok: yes, acquired: yes, stale: yes, owner: al_payload, error: nothing}
                end
                give back {ok: no, acquired: no, stale: yes, owner: nothing, error: al_takeover.error}
            end
            set al_pid_info to lock_pid_parse(al_parsed.owner)
            if al_pid_info.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: "lock owner pid is missing or invalid"}
            end
            set al_owner_pid to al_pid_info.value
            if al_owner_pid <= 0 then
                give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: "cannot verify lock owner pid " + to_text(al_owner_pid)}
            end
            if al_owner_pid is al_pid_norm then
                give back {ok: yes, acquired: yes, stale: no, owner: al_parsed.owner, error: nothing}
            end
            if pid_alive(al_owner_pid) is yes then
                give back {ok: no, acquired: no, stale: no, owner: al_parsed.owner, error: "another api_tester run owns the lock (pid " + to_text(al_owner_pid) + ")"}
            end
            set al_stale to yes
            set al_takeover to takeover_lock(al_path, al_loaded.text, al_payload_text)
            if al_takeover.ok is yes then
                give back {ok: yes, acquired: yes, stale: yes, owner: al_payload, error: nothing}
            end
            give back {ok: no, acquired: no, stale: yes, owner: al_parsed.owner, error: al_takeover.error}
        end
    end
    set al_error_text to "cannot create lock: " + al_path
    if al_create_problem is not "" then
        set al_error_text to al_error_text + ": " + al_create_problem
    end
    give back {ok: no, acquired: no, stale: al_stale, owner: nothing, error: al_error_text}
end
to release_lock(rel_path, rel_pid)
    if is_text(rel_path) is no then
        give back {ok: no, error: "no lock path given"}
    end
    if trim(rel_path) is "" then
        give back {ok: no, error: "no lock path given"}
    end
    set rel_safe to file_is_safe_regular(rel_path)
    if rel_safe.ok is no then
        give back {ok: no, error: rel_safe.error}
    end
    if rel_safe.exists is no then
        give back {ok: yes, error: nothing}
    end
    set rel_pid_norm to 0
    set rel_pid_num to as_number_or(rel_pid, 0)
    if is_finite_number(rel_pid_num) is yes then
        if rel_pid_num > 0 then
            set rel_pid_norm to math.floor(rel_pid_num)
        end
    end
    set rel_loaded to read_text_file_limited(rel_path, 65536)
    if rel_loaded.ok is no then
        give back {ok: no, error: rel_loaded.error}
    end
    set rel_current to parse_lock_text(rel_loaded.text)
    if rel_current.ok is yes then
        set rel_pid_info to lock_pid_parse(rel_current.owner)
        if rel_pid_info.ok is no then
            give back {ok: no, error: "lock owner pid is missing or invalid"}
        end
        set rel_owner_pid to rel_pid_info.value
        if rel_owner_pid > 0 and rel_owner_pid is not rel_pid_norm then
            give back {ok: no, error: "lock is owned by pid " + to_text(rel_owner_pid)}
        end
        if rel_owner_pid is 0 and rel_pid_norm is not 0 then
            give back {ok: no, error: "lock owner pid cannot be verified (pid 0)"}
        end
    end
    set rel_recheck to file_is_safe_regular(rel_path)
    if rel_recheck.ok is no then
        give back {ok: no, error: rel_recheck.error}
    end
    if rel_recheck.exists is no then
        give back {ok: yes, error: nothing}
    end
    try
        files.delete(rel_path)
    catch error of Error rel_problem
        give back {ok: no, error: "cannot remove lock: " + as_text(rel_problem.message)}
    end
    give back {ok: yes, error: nothing}
end
to default_lock_path(dlp_path)
    if is_text(dlp_path) is no then
        give back ""
    end
    if trim(dlp_path) is "" then
        give back ""
    end
    give back dlp_path + LOCK_SUFFIX
end
to load_history_relaxed(lhr_path)
    if is_text(lhr_path) is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if trim(lhr_path) is "" then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: no, error: "no history path given"}
    end
    if files.exists(lhr_path) is no then
        give back {ok: yes, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: yes, error: nothing}
    end
    set lhr_loaded to read_text_file_limited(lhr_path, MAX_HISTORY_READ_BYTES)
    if lhr_loaded.ok is no then
        give back {ok: no, entries: [], valid: 0, invalid: 0, count: 0, size: 0, recovered: no, fresh: no, error: lhr_loaded.error}
    end
    set lhr_stats to history_text_stats(lhr_loaded.text)
    set lhr_parsed to parse_history_text(lhr_loaded.text)
    set lhr_recovered to no
    if lhr_parsed.invalid > 0 then
        set lhr_recovered to yes
    end
    give back {ok: yes, entries: lhr_parsed.entries, valid: lhr_parsed.valid, invalid: lhr_parsed.invalid, count: lhr_stats.count, size: length(bytes.from_text(lhr_loaded.text)), recovered: lhr_recovered, fresh: no, error: nothing}
end
to clear_history(ch_path)
    if is_text(ch_path) is no then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: no, error: "no history path given"}
    end
    if trim(ch_path) is "" then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: no, error: "no history path given"}
    end
    set ch_backup_path to ch_path + BACKUP_SUFFIX
    if files.exists(ch_path) is no then
        set ch_backup_removed to ""
        if files.exists(ch_backup_path) is yes then
            as_remove_quiet(ch_backup_path)
            if files.exists(ch_backup_path) is yes then
                give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: yes, error: "cannot remove history backup: " + ch_backup_path}
            end
            set ch_backup_removed to ch_backup_path
        end
        give back {ok: yes, cleared: 0, valid: 0, invalid: 0, backup: ch_backup_removed, fresh: yes, error: nothing}
    end
    set ch_loaded to load_history_relaxed(ch_path)
    if ch_loaded.ok is no then
        give back {ok: no, cleared: 0, valid: 0, invalid: 0, backup: "", fresh: no, error: ch_loaded.error}
    end
    set ch_pid to current_pid()
    set ch_lock_path to default_lock_path(ch_path)
    if paths_alias(ch_path, ch_lock_path) then
        give back {ok: no, cleared: 0, valid: ch_loaded.valid, invalid: ch_loaded.invalid, backup: "", fresh: no, error: "history and lock paths must be different files"}
    end
    set ch_acquired to acquire_lock(ch_lock_path, ch_pid)
    if ch_acquired.ok is no then
        give back {ok: no, cleared: 0, valid: ch_loaded.valid, invalid: ch_loaded.invalid, backup: "", fresh: no, error: ch_acquired.error}
    end
    set ch_written to atomic_write(ch_path, "", "history")
    if ch_written.ok is no then
        release_lock(ch_lock_path, ch_pid)
        give back {ok: no, cleared: 0, valid: ch_loaded.valid, invalid: ch_loaded.invalid, backup: "", fresh: no, error: ch_written.error}
    end
    as_remove_quiet(ch_backup_path)
    release_lock(ch_lock_path, ch_pid)
    if files.exists(ch_backup_path) is yes then
        give back {ok: no, cleared: ch_loaded.valid + ch_loaded.invalid, valid: 0, invalid: 0, backup: "", fresh: no, error: "history cleared but backup could not be removed: " + ch_backup_path}
    end
    give back {ok: yes, cleared: ch_loaded.valid + ch_loaded.invalid, valid: 0, invalid: 0, backup: ch_written.backup, fresh: no, error: nothing}
end
to append_history(ah_path, ah_entry, ah_limit)
    if is_text(ah_path) is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "no history path given"}
    end
    if trim(ah_path) is "" then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "no history path given"}
    end
    if is_record(ah_entry) is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history entry must be an object"}
    end
    set ah_wanted_limit to as_number_or(ah_limit, DEFAULT_HISTORY_LIMIT)
    set ah_wanted_limit to as_clamp(ah_wanted_limit, 0, MAX_HISTORY_LIMIT)
    set ah_pid to current_pid()
    set ah_lock_path to default_lock_path(ah_path)
    if paths_alias(ah_path, ah_lock_path) then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history and lock paths must be different files"}
    end
    set ah_line to encode_history_line(ah_entry)
    if length(bytes.from_text(ah_line)) > MAX_HISTORY_LINE_BYTES then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history entry is too large: " + to_text(length(bytes.from_text(ah_line))) + " bytes (max " + to_text(MAX_HISTORY_LINE_BYTES) + ")"}
    end
    set ah_acquired to acquire_lock(ah_lock_path, ah_pid)
    if ah_acquired.ok is no then
        give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_acquired.error}
    end
    set ah_existing_entries to []
    set ah_existing_invalid to 0
    set ah_backup_recovered to no
    set ah_backup_repaired to 0
    if files.exists(ah_path) is no and files.exists(ah_path + BACKUP_SUFFIX) is yes then
        set ah_recovery to recover_history(ah_path)
        if ah_recovery.ok is no then
            release_lock(ah_lock_path, ah_pid)
            give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_recovery.error}
        end
        if ah_recovery.restored is yes then
            set ah_backup_recovered to yes
            set ah_backup_repaired to ah_recovery.repaired
        end
    end
    if files.exists(ah_path) is yes then
        set ah_existing to read_text_file_limited(ah_path, MAX_HISTORY_READ_BYTES)
        if ah_existing.ok is no then
            release_lock(ah_lock_path, ah_pid)
            give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_existing.error}
        end
        set ah_existing_stats to history_text_stats(ah_existing.text)
        if ah_existing_stats.too_many is yes and ah_wanted_limit is 0 then
            release_lock(ah_lock_path, ah_pid)
            give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: "history has too many entries: " + to_text(ah_existing_stats.count)}
        end
        set ah_existing_parsed to parse_history_text(ah_existing.text)
        set ah_existing_entries to ah_existing_parsed.entries
        set ah_existing_invalid to ah_existing_parsed.invalid
        if length(ah_existing_entries) is 0 and ah_existing_invalid > 0 and files.exists(ah_path + BACKUP_SUFFIX) is yes then
            set ah_corrupt_invalid to ah_existing_invalid
            set ah_recovery to recover_history(ah_path)
            if ah_recovery.ok is no then
                release_lock(ah_lock_path, ah_pid)
                give back {ok: no, appended: no, count: 0, pruned: 0, repaired: 0, recovered: no, error: ah_recovery.error}
            end
            if ah_recovery.restored is yes then
                set ah_backup_recovered to yes
                set ah_existing_entries to ah_recovery.entries
                set ah_existing_invalid to ah_corrupt_invalid
            end
        end
    end
    if length(ah_existing_entries) >= MAX_HISTORY_FILE_LINES and ah_wanted_limit is 0 then
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: no, count: length(ah_existing_entries), pruned: 0, repaired: 0, recovered: no, error: "history is full: " + to_text(length(ah_existing_entries)) + " entries"}
    end
    set ah_all to as_list_slice(ah_existing_entries, 0, length(ah_existing_entries))
    append("ah_all", ah_entry)
    set ah_plan to history_plan(ah_all, ah_wanted_limit)
    if ah_plan.ok is no then
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: no, count: length(ah_existing_entries), pruned: 0, repaired: 0, recovered: no, error: "history entry would exceed the " + to_text(MAX_STATE_FILE_BYTES) + " byte history limit"}
    end
    set ah_written to atomic_write(ah_path, ah_plan.content, "history")
    if ah_written.ok is no then
        release_lock(ah_lock_path, ah_pid)
        give back {ok: no, appended: no, count: length(ah_existing_entries), pruned: 0, repaired: 0, recovered: no, error: ah_written.error}
    end
    release_lock(ah_lock_path, ah_pid)
    set ah_pruned to length(ah_existing_entries) + 1 - length(ah_plan.entries)
    set ah_repaired to ah_existing_invalid + ah_backup_repaired
    set ah_recovered to no
    if ah_pruned > 0 or ah_repaired > 0 or ah_backup_recovered is yes then
        set ah_recovered to yes
    end
    give back {ok: yes, appended: yes, count: length(ah_plan.entries), pruned: ah_pruned, repaired: ah_repaired, recovered: ah_recovered, error: nothing}
end
to repair_history(rh_path)
    if is_text(rh_path) is no then
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: "no history path given"}
    end
    if trim(rh_path) is "" then
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: "no history path given"}
    end
    set rh_recovery_repaired to 0
    if files.exists(rh_path) is no then
        set rh_recovery to recover_history(rh_path)
        if rh_recovery.ok is no then
            give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_recovery.error}
        end
        if rh_recovery.fresh is yes then
            give back {ok: yes, repaired: 0, valid: 0, invalid: 0, fresh: yes, backup: "", error: nothing}
        end
        set rh_recovery_repaired to rh_recovery.repaired
    end
    set rh_loaded to load_history_relaxed(rh_path)
    if rh_loaded.ok is no then
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_loaded.error}
    end
    if rh_loaded.invalid is 0 and rh_loaded.size <= MAX_STATE_FILE_BYTES and rh_loaded.count <= MAX_HISTORY_FILE_LINES then
        give back {ok: yes, repaired: rh_recovery_repaired, valid: rh_loaded.valid, invalid: 0, fresh: no, backup: "", error: nothing}
    end
    set rh_pid to current_pid()
    set rh_lock_path to default_lock_path(rh_path)
    if paths_alias(rh_path, rh_lock_path) then
        give back {ok: no, repaired: 0, valid: rh_loaded.valid, invalid: rh_loaded.invalid, fresh: no, backup: "", error: "history and lock paths must be different files"}
    end
    set rh_acquired to acquire_lock(rh_lock_path, rh_pid)
    if rh_acquired.ok is no then
        give back {ok: no, repaired: 0, valid: rh_loaded.valid, invalid: rh_loaded.invalid, fresh: no, backup: "", error: rh_acquired.error}
    end
    set rh_reloaded to load_history_relaxed(rh_path)
    if rh_reloaded.ok is no then
        release_lock(rh_lock_path, rh_pid)
        give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_reloaded.error}
    end
    set rh_recovered_repairs to 0
    if rh_reloaded.valid is 0 and rh_reloaded.invalid > 0 and files.exists(rh_path + BACKUP_SUFFIX) is yes then
        set rh_corrupt_invalid to rh_reloaded.invalid
        set rh_recovery to recover_history(rh_path)
        if rh_recovery.ok is no then
            release_lock(rh_lock_path, rh_pid)
            give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_recovery.error}
        end
        if rh_recovery.restored is yes then
            set rh_recovered_repairs to rh_corrupt_invalid
            set rh_reloaded to load_history_relaxed(rh_path)
            if rh_reloaded.ok is no then
                release_lock(rh_lock_path, rh_pid)
                give back {ok: no, repaired: 0, valid: 0, invalid: 0, fresh: no, backup: "", error: rh_reloaded.error}
            end
        end
    end
    set rh_plan to history_plan(rh_reloaded.entries, MAX_HISTORY_FILE_LINES)
    if rh_plan.ok is no then
        release_lock(rh_lock_path, rh_pid)
        give back {ok: no, repaired: 0, valid: rh_reloaded.valid, invalid: rh_reloaded.invalid, fresh: no, backup: "", error: "history is too large to repair"}
    end
    set rh_written to atomic_write(rh_path, rh_plan.content, "history")
    release_lock(rh_lock_path, rh_pid)
    if rh_written.ok is no then
        give back {ok: no, repaired: 0, valid: rh_reloaded.valid, invalid: rh_reloaded.invalid, fresh: no, backup: "", error: rh_written.error}
    end
    set rh_repaired to rh_reloaded.invalid + rh_plan.dropped + rh_recovered_repairs + rh_recovery_repaired
    give back {ok: yes, repaired: rh_repaired, valid: length(rh_plan.entries), invalid: 0, fresh: no, backup: rh_written.backup, error: nothing}
end
to import_entry_valid(iev_entry)
    if is_record(iev_entry) is no then
        give back no
    end
    set iev_line to encode_history_line(iev_entry)
    if length(bytes.from_text(iev_line)) > MAX_HISTORY_LINE_BYTES then
        give back no
    end
    give back yes
end
to parse_import_line(pil_line)
    if is_text(pil_line) is no then
        give back nothing
    end
    if length(bytes.from_text(pil_line)) > MAX_HISTORY_LINE_BYTES then
        give back nothing
    end
    set pil_checksummed to no
    if length(pil_line) > 64 then
        set pil_separator to text.index_of(pil_line, " ")
        if pil_separator is 64 then
            if regex.is_match(text.slice(pil_line, 0, 64), "^[0-9a-fA-F]+$") then
                set pil_checksummed to yes
            end
        end
    end
    if pil_checksummed is yes then
        set pil_separator to text.index_of(pil_line, " ")
        set pil_checksum to text.slice(pil_line, 0, pil_separator)
        set pil_body to text.slice(pil_line, pil_separator + 1, length(pil_line) - pil_separator - 1)
        if history_checksum_matches(pil_body, pil_checksum) is no then
            give back nothing
        end
        set pil_parsed to nothing
        try
            set pil_parsed to json.parse(pil_body)
        catch pil_error
            set pil_parsed to nothing
        end
        if import_entry_valid(pil_parsed) is yes then
            give back pil_parsed
        end
        give back nothing
    end
    set pil_parsed to nothing
    try
        set pil_parsed to json.parse(pil_line)
    catch pil_error
        set pil_parsed to nothing
    end
    if import_entry_valid(pil_parsed) is yes then
        give back pil_parsed
    end
    give back nothing
end
to parse_import_text(pit_text)
    set pit_entries to []
    set pit_invalid to 0
    set pit_total to 0
    set pit_clean to strip_bom(pit_text)
    if starts_with(trim(pit_clean), "[") then
        set pit_parsed to nothing
        try
            set pit_parsed to json.parse(pit_clean)
        catch pit_error
            set pit_parsed to nothing
        end
        if is_list(pit_parsed) is no then
            give back {entries: [], invalid: 1, total: 1}
        end
        for each pit_item in pit_parsed
            set pit_total to pit_total + 1
            if import_entry_valid(pit_item) is yes then
                append("pit_entries", pit_item)
            else
                set pit_invalid to pit_invalid + 1
            end
        end
        give back {entries: pit_entries, invalid: pit_invalid, total: pit_total}
    end
    for each pit_line in text.split(pit_clean, "\n")
        set pit_line to text.replace(pit_line, "\r", "")
        if trim(pit_line) is not "" then
            set pit_total to pit_total + 1
            set pit_entry to parse_import_line(pit_line)
            if pit_entry is nothing then
                set pit_invalid to pit_invalid + 1
            else
                append("pit_entries", pit_entry)
            end
        end
    end
    give back {entries: pit_entries, invalid: pit_invalid, total: pit_total}
end
to import_history(ih_target, ih_source, ih_limit)
    if is_text(ih_target) is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: as_text(ih_target), recovered: no, backup: "", error: "no history path given"}
    end
    if trim(ih_target) is "" then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: as_text(ih_target), recovered: no, backup: "", error: "no history path given"}
    end
    if is_text(ih_source) is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: ih_target, recovered: no, backup: "", error: "no import source path given"}
    end
    if trim(ih_source) is "" then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: as_text(ih_source), target: ih_target, recovered: no, backup: "", error: "no import source path given"}
    end
    if paths_alias(ih_target, ih_source) then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: "history and import source must be different files"}
    end
    if files.exists(ih_source) is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: "import source not found: " + ih_source}
    end
    set ih_loaded to read_text_file_limited(ih_source, MAX_HISTORY_READ_BYTES)
    if ih_loaded.ok is no then
        give back {ok: no, imported: 0, invalid: 0, total: 0, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_loaded.error}
    end
    set ih_parsed to parse_import_text(ih_loaded.text)
    if length(ih_parsed.entries) is 0 then
        set ih_problem to "import source has no history entries"
        if ih_parsed.invalid > 0 then
            set ih_problem to "import source has no valid history entries: " + to_text(ih_parsed.invalid) + " invalid"
        end
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: 0, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_problem}
    end
    set ih_wanted_limit to as_clamp(as_number_or(ih_limit, DEFAULT_HISTORY_LIMIT), 0, MAX_HISTORY_LIMIT)
    set ih_pid to current_pid()
    set ih_lock_path to default_lock_path(ih_target)
    if paths_alias(ih_target, ih_lock_path) then
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: no, backup: "", error: "history and lock paths must be different files"}
    end
    set ih_acquired to acquire_lock(ih_lock_path, ih_pid)
    if ih_acquired.ok is no then
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_acquired.error}
    end
    set ih_recovered to no
    set ih_existing_entries to []
    if files.exists(ih_target) is yes or files.exists(ih_target + BACKUP_SUFFIX) is yes then
        set ih_existing to recover_history(ih_target)
        if ih_existing.ok is no then
            release_lock(ih_lock_path, ih_pid)
            give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: 0, count: 0, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: no, backup: "", error: ih_existing.error}
        end
        if ih_existing.restored is yes or ih_existing.recovered is yes then
            set ih_recovered to yes
        end
        set ih_existing_entries to ih_existing.entries
    end
    set ih_existing_count to length(ih_existing_entries)
    set ih_all to as_list_slice(ih_existing_entries, 0, ih_existing_count)
    for each ih_entry in ih_parsed.entries
        append("ih_all", ih_entry)
    end
    set ih_plan to history_plan(ih_all, ih_wanted_limit)
    if ih_plan.ok is no then
        release_lock(ih_lock_path, ih_pid)
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: ih_existing_count, count: ih_existing_count, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: ih_recovered, backup: "", error: "import would exceed the " + to_text(MAX_STATE_FILE_BYTES) + " byte history limit"}
    end
    set ih_written to atomic_write(ih_target, ih_plan.content, "history")
    if ih_written.ok is no then
        release_lock(ih_lock_path, ih_pid)
        give back {ok: no, imported: 0, invalid: ih_parsed.invalid, total: ih_parsed.total, existing: ih_existing_count, count: ih_existing_count, dropped: 0, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: ih_recovered, backup: "", error: ih_written.error}
    end
    release_lock(ih_lock_path, ih_pid)
    set ih_dropped to ih_existing_count + length(ih_parsed.entries) - length(ih_plan.entries)
    if ih_dropped < 0 then
        set ih_dropped to 0
    end
    give back {ok: yes, imported: length(ih_parsed.entries), invalid: ih_parsed.invalid, total: ih_parsed.total, existing: ih_existing_count, count: length(ih_plan.entries), dropped: ih_dropped, limit: ih_wanted_limit, source: ih_source, target: ih_target, recovered: ih_recovered, backup: ih_written.backup, error: nothing}
end
to flaky_names(fn_entries)
    set fn_seen to as_map_new()
    set fn_names to []
    if is_list(fn_entries) is no then
        give back fn_names
    end
    for each fn_entry in fn_entries
        set fn_requests to as_record_get(fn_entry, "requests", [])
        set fn_run to as_map_new()
        if is_list(fn_requests) then
            for each fn_request in fn_requests
                set fn_name to as_text(as_record_get(fn_request, "name", ""))
                if fn_name is not "" then
                    set fn_current to as_map_get(fn_run, fn_name, {passed: no, failed: no})
                    if as_record_get(fn_request, "ok", no) is yes then
                        set fn_current.passed to yes
                    else
                        set fn_current.failed to yes
                    end
                    set fn_run to as_map_put(fn_run, fn_name, fn_current)
                end
            end
        end
        for each fn_pair in fn_run.entries
            set fn_flags to fn_pair[1]
            set fn_totals to as_map_get(fn_seen, fn_pair[0], {passed_runs: 0, failed_runs: 0})
            if as_record_get(fn_flags, "failed", no) is yes then
                set fn_totals.failed_runs to fn_totals.failed_runs + 1
            else if as_record_get(fn_flags, "passed", no) is yes then
                set fn_totals.passed_runs to fn_totals.passed_runs + 1
            end
            set fn_seen to as_map_put(fn_seen, fn_pair[0], fn_totals)
        end
    end
    for each fn_pair in fn_seen.entries
        set fn_totals to fn_pair[1]
        if as_record_get(fn_totals, "passed_runs", 0) > 0 and as_record_get(fn_totals, "failed_runs", 0) > 0 then
            append("fn_names", fn_pair[0])
        end
    end
    give back sort(fn_names)
end
to history_summary(hs_entries)
    set hs_runs to 0
    set hs_passed to 0
    set hs_failed to 0
    set hs_regressed to 0
    set hs_dry_runs to 0
    set hs_attempts to 0
    set hs_retried to 0
    set hs_first_epoch to -1
    set hs_latest to nothing
    set hs_latest_epoch to -1
    set hs_entries_safe to []
    if is_list(hs_entries) then
        set hs_entries_safe to hs_entries
    end
    for each hs_entry in hs_entries_safe
        set hs_runs to hs_runs + 1
        if as_record_get(hs_entry, "ok", no) is yes then
            set hs_passed to hs_passed + 1
        else
            set hs_failed to hs_failed + 1
        end
        if as_record_get(hs_entry, "regressed", no) is yes then
            set hs_regressed to hs_regressed + 1
        end
        if as_record_get(hs_entry, "dry_run", no) is yes then
            set hs_dry_runs to hs_dry_runs + 1
        end
        set hs_entry_requests to as_record_get(hs_entry, "requests", [])
        if is_list(hs_entry_requests) then
            for each hs_request in hs_entry_requests
                set hs_request_attempts to as_number_or(as_record_get(hs_request, "attempts", 1), 1)
                if hs_request_attempts < 0 then
                    set hs_request_attempts to 0
                end
                set hs_attempts to hs_attempts + hs_request_attempts
                if hs_request_attempts > 1 then
                    set hs_retried to hs_retried + 1
                end
            end
        end
        set hs_epoch to as_number_or(as_record_get(hs_entry, "epoch", -1), -1)
        if hs_epoch >= 0 then
            if hs_first_epoch < 0 or hs_epoch < hs_first_epoch then
                set hs_first_epoch to hs_epoch
            end
        end
        if hs_epoch > hs_latest_epoch then
            set hs_latest_epoch to hs_epoch
            set hs_latest to hs_entry
        end
    end
    set hs_rate to 0
    if hs_runs > 0 then
        set hs_rate to math.round(hs_passed * 1000 / hs_runs) / 10
    end
    set hs_flaky to flaky_names(hs_entries_safe)
    give back {runs: hs_runs, passed_runs: hs_passed, failed_runs: hs_failed, regressed_runs: hs_regressed, dry_runs: hs_dry_runs, total_attempts: hs_attempts, retried_requests: hs_retried, pass_rate: hs_rate, first_epoch: hs_first_epoch, latest_epoch: hs_latest_epoch, flaky_count: length(hs_flaky), latest: hs_latest, flaky: hs_flaky}
end
to compare_reports(cr_baseline, cr_current)
    if is_record(cr_baseline) is no then
        give back {ok: no, regressions: [], fixed: [], new: [], removed: [], unchanged: 0, regressed: no, changed: no, error: "baseline is not a report object"}
    end
    if is_record(cr_current) is no then
        give back {ok: no, regressions: [], fixed: [], new: [], removed: [], unchanged: 0, regressed: no, changed: no, error: "current report is not an object"}
    end
    set cr_base_statuses to request_statuses(cr_baseline)
    set cr_cur_statuses to request_statuses(cr_current)
    set cr_base_map to as_map_new()
    set cr_cur_map to as_map_new()
    for each cr_status in cr_base_statuses
        set cr_base_map to as_map_put(cr_base_map, cr_status.key, cr_status)
    end
    for each cr_status in cr_cur_statuses
        set cr_cur_map to as_map_put(cr_cur_map, cr_status.key, cr_status)
    end
    set cr_regressions to []
    set cr_fixed to []
    set cr_new to []
    set cr_removed to []
    set cr_unchanged to 0
    for each cr_status in cr_cur_statuses
        set cr_previous to as_map_get(cr_base_map, cr_status.key, nothing)
        if cr_previous is nothing then
            append("cr_new", cr_status)
        else if as_record_get(cr_previous, "ok", no) is yes and cr_status.ok is no then
            append("cr_regressions", cr_status)
        else if as_record_get(cr_previous, "ok", no) is no and cr_status.ok is yes then
            append("cr_fixed", cr_status)
        else
            set cr_unchanged to cr_unchanged + 1
        end
    end
    for each cr_status in cr_base_statuses
        if as_map_get(cr_cur_map, cr_status.key, nothing) is nothing then
            append("cr_removed", cr_status)
        end
    end
    set cr_regressed to no
    if length(cr_regressions) > 0 then
        set cr_regressed to yes
    end
    set cr_changed to no
    if length(cr_regressions) > 0 or length(cr_fixed) > 0 or length(cr_new) > 0 or length(cr_removed) > 0 then
        set cr_changed to yes
    end
    give back {ok: yes, regressions: cr_regressions, fixed: cr_fixed, new: cr_new, removed: cr_removed, unchanged: cr_unchanged, regressed: cr_regressed, changed: cr_changed, error: nothing}
end
export all
