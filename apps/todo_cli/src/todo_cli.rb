import sys
module TodoCli
    constant STORE_VERSION to 1
    constant DAY_SECONDS to 86400
    constant DEFAULT_STORE to ".todo_cli.json"
    constant APP_NAME to "todo_cli"
    constant APP_VERSION to "0.2.0"
    constant LOCK_SUFFIX to ".lock"
    constant LOCK_STALE_SECONDS to 300
    constant LOCK_PENDING_GRACE_SECONDS to 0.25
    constant BACKUP_SUFFIX to ".bak"
    constant MAX_LOCK_WAIT to 5
    constant MIN_LOCK_POLL to 0.001
    constant MAX_LOCK_ATTEMPTS to 5000
    constant MIN_TIMESTAMP to -62135596800
    constant MAX_TIMESTAMP to 253402300799
    constant MAX_TASK_ID to 9007199254740991
    constant MAX_STORE_BYTES to 4194304
    constant MAX_LOCK_BYTES to 65536
    constant MAX_PROC_BYTES to 65536
    constant MAX_TASKS to 10000
    constant MAX_TITLE_BYTES to 65536
    constant MAX_TAG_BYTES to 65536
    constant MAX_TAGS_PER_TASK to 256
    constant MAX_JSON_DEPTH to 64
    constant MAX_JSON_NODES to 500000
    constant MAX_LOCK_JSON_DEPTH to 16
    constant MAX_LOCK_JSON_NODES to 1024
    constant MAX_NAME_BYTES to 255
    constant SIBLING_TAIL_RESERVE to 64
    to text_byte_len(value)
        if not is_text(value) then
            give back -1
        end
        try
            give back length(bytes.from_text(value))
        catch error
            give back -1
        end
    end
    to time_now_float()
        set tnf_now to time.now()
        give back tnf_now.seconds + tnf_now.nanoseconds / 1000000000
    end
    to bounded_text_prefix(value, max_bytes)
        set btp_text to value
        if max_bytes <= 0 then
            give back ""
        end
        while text_byte_len(btp_text) > max_bytes and length(btp_text) > 0
            set btp_text to text.slice(btp_text, 0, length(btp_text) - 1)
        end
        give back btp_text
    end
    to bounded_sibling_stem(base_name, marker, reserve)
        set bss_plain to base_name + marker
        if text_byte_len(bss_plain) + reserve <= MAX_NAME_BYTES then
            give back bss_plain
        end
        set bss_hash to text.slice(hash.sha256(base_name), 0, 16)
        set bss_tail to "~" + bss_hash + marker
        set bss_budget to MAX_NAME_BYTES - reserve - text_byte_len(bss_tail)
        if bss_budget < 1 then
            set bss_budget to 1
        end
        give back bounded_text_prefix(base_name, bss_budget) + bss_tail
    end
    to bounded_child_tail(base_name, marker, tail, reserve)
        set bct_stem to bounded_sibling_stem(base_name, marker, reserve)
        set bct_combined to bct_stem + tail
        if text_byte_len(bct_combined) <= MAX_NAME_BYTES then
            give back bct_combined
        end
        set bct_suffix to text.slice(hash.sha256(tail), 0, 12)
        set bct_fallback to bounded_sibling_stem(base_name, marker, 16) + "-" + bct_suffix
        if text_byte_len(bct_fallback) <= MAX_NAME_BYTES then
            give back bct_fallback
        end
        give back bounded_text_prefix(bct_fallback, MAX_NAME_BYTES)
    end
    to empty_store()
        give back {version: STORE_VERSION, next_id: 1, tasks: []}
    end
    to default_store_path()
        give back DEFAULT_STORE
    end
    to day_seconds()
        give back DAY_SECONDS
    end
    to is_not_empty(value)
        give back value is not ""
    end
    to numeric_or(value, fallback)
        if is_number(value) then
            give back value
        end
        set no_parsed to fallback
        try
            set no_parsed to to_number(value)
        catch error
            set no_parsed to fallback
        end
        give back no_parsed
    end
    to safe_lstat(path)
        if not is_text(path) then
            give back nothing
        end
        if trim(path) is "" then
            give back nothing
        end
        try
            give back path.lstat(path)
        catch error
            give back nothing
        end
    end
    to metadata_is_regular(meta)
        if not is_record(meta) then
            give back no
        end
        if meta.is_symlink is yes then
            give back no
        end
        if not is_text(meta.kind) then
            give back no
        end
        if meta.kind is not "file" then
            give back no
        end
        give back yes
    end
    to resolve_real_quiet(path)
        if not is_text(path) then
            give back ""
        end
        if trim(path) is "" then
            give back ""
        end
        try
            give back to_text(path.realpath(path))
        catch error
            try
                give back to_text(path.resolve(path))
            catch error
                give back to_text(path.normalize(path))
            end
        end
    end
    to join_path_text(jp_left, jp_right)
        if not is_text(jp_left) then
            if is_text(jp_right) then
                give back jp_right
            end
            give back ""
        end
        if not is_text(jp_right) or jp_right is "" then
            give back jp_left
        end
        if jp_left is "" then
            give back jp_right
        end
        if text.ends_with(jp_left, "/") then
            give back jp_left + jp_right
        end
        give back jp_left + "/" + jp_right
    end
    to valid_leaf_name(name)
        if not is_text(name) or name is "" then
            give back no
        end
        if name is "." or name is ".." then
            give back no
        end
        if contains(name, "/") or contains(name, "\\") then
            give back no
        end
        give back yes
    end
    to path_lstat_safe(target)
        if not is_text(target) or trim(target) is "" then
            give back nothing
        end
        try
            set pls_meta to path.lstat(target)
            if is_record(pls_meta) then
                give back pls_meta
            end
        catch error
            give back nothing
        end
        give back nothing
    end
    to path_entry_exists(target)
        if path_lstat_safe(target) is nothing then
            give back no
        end
        give back yes
    end
    to path_realpath_safe(target)
        if not is_text(target) or trim(target) is "" then
            give back nothing
        end
        try
            set prp_real to path.realpath(target)
            if prp_real is not nothing then
                if is_text(to_text(prp_real)) then
                    give back to_text(prp_real)
                end
            end
        catch error
            give back nothing
        end
        give back nothing
    end
    to path_same_file_safe(left, right)
        if not is_text(left) or trim(left) is "" or not is_text(right) or trim(right) is "" then
            give back no
        end
        try
            if path.same_file(left, right) is yes then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end
    to path_stat_is_regular(meta)
        if not is_record(meta) then
            give back no
        end
        if meta.is_symlink is yes then
            give back no
        end
        if not is_text(meta.kind) then
            give back no
        end
        if meta.kind is not "file" then
            give back no
        end
        give back yes
    end
    to path_appears_symlink(target)
        set pas_meta to path_lstat_safe(target)
        if pas_meta is nothing then
            give back no
        end
        if pas_meta.is_symlink is yes or pas_meta.kind is "symlink" then
            give back yes
        end
        give back no
    end
    to path_lexical_has_parent_traversal(target)
        if not is_text(target) or target is "" then
            give back yes
        end
        for each plh_part in text.split(target, "/")
            if plh_part is ".." then
                give back yes
            end
        end
        for each plh_part in text.split(target, "\\")
            if plh_part is ".." then
                give back yes
            end
        end
        give back no
    end
    to path_has_symlink_ancestor(target)
        if not is_text(target) or trim(target) is "" then
            give back no
        end
        set psa_current to to_text(path.normalize(target))
        set psa_steps to 0
        while psa_steps < 4097
            set psa_steps to psa_steps + 1
            set psa_parent_result to nothing
            try
                set psa_parent_result to path.parent(psa_current)
            catch error
                give back yes
            end
            if psa_parent_result is nothing then
                give back no
            end
            set psa_parent to to_text(psa_parent_result)
            if psa_parent is "" or psa_parent is "." or psa_parent is psa_current then
                give back no
            end
            set psa_meta to path_lstat_safe(psa_parent)
            if psa_meta is not nothing then
                if psa_meta.is_symlink is yes or psa_meta.kind is "symlink" then
                    give back yes
                end
                if not is_text(psa_meta.kind) or psa_meta.kind is not "directory" then
                    give back yes
                end
            end
            if psa_parent is "/" then
                give back no
            end
            set psa_current to psa_parent
        end
        give back yes
    end
    to path_parent_snapshot(target)
        set pps_parent to "."
        if not is_text(target) or trim(target) is "" then
            give back {ok: no, parent: pps_parent, real: "", message: "Target path is invalid."}
        end
        try
            set pps_parent_result to path.parent(target)
            if pps_parent_result is not nothing then
                set pps_parent_text to to_text(pps_parent_result)
                if pps_parent_text is not "" then
                    set pps_parent to pps_parent_text
                end
            end
        catch error
            give back {ok: no, parent: pps_parent, real: "", message: "Cannot inspect parent directory."}
        end
        set pps_real to path_realpath_safe(pps_parent)
        if pps_real is nothing then
            give back {ok: no, parent: pps_parent, real: "", message: "Cannot resolve parent directory."}
        end
        if path_same_file_safe(pps_parent, pps_real) is no then
            give back {ok: no, parent: pps_parent, real: "", message: "Parent directory changed while resolving."}
        end
        set pps_stat to path_lstat_safe(pps_real)
        if pps_stat is nothing or pps_stat.is_symlink is yes or pps_stat.kind is not "directory" then
            give back {ok: no, parent: pps_parent, real: "", message: "Parent is not a directory."}
        end
        give back {ok: yes, parent: pps_parent, real: pps_real, message: ""}
    end
    to path_parent_unchanged(snap, target)
        if not is_record(snap) or snap.ok is not yes then
            give back no
        end
        set ppu_parent_now to "."
        if not is_text(target) or trim(target) is "" then
            give back no
        end
        try
            set ppu_parent_result to path.parent(target)
            if ppu_parent_result is not nothing then
                set ppu_parent_text to to_text(ppu_parent_result)
                if ppu_parent_text is not "" then
                    set ppu_parent_now to ppu_parent_text
                end
            end
        catch error
            give back no
        end
        if ppu_parent_now is not snap.parent then
            give back no
        end
        if path_realpath_safe(ppu_parent_now) is not snap.real then
            give back no
        end
        if path_same_file_safe(ppu_parent_now, snap.real) is no then
            give back no
        end
        give back yes
    end
    to path_chain_snapshot(target)
        if not is_text(target) or trim(target) is "" then
            give back {ok: no, entries: [], message: "Target path is invalid."}
        end
        set pcs_entries to []
        set pcs_current to target
        set pcs_steps to 0
        while pcs_steps < 4096
            set pcs_steps to pcs_steps + 1
            set pcs_parent_result to nothing
            try
                set pcs_parent_result to path.parent(pcs_current)
            catch error
                give back {ok: no, entries: [], message: "Cannot inspect ancestor directory."}
            end
            if pcs_parent_result is nothing then
                break
            end
            set pcs_parent to to_text(pcs_parent_result)
            if pcs_parent is "" or pcs_parent is "." or pcs_parent is pcs_current then
                break
            end
            set pcs_stat to path_lstat_safe(pcs_parent)
            if pcs_stat is nothing then
                give back {ok: no, entries: [], message: "Missing ancestor directory."}
            end
            if pcs_stat.is_symlink is yes or pcs_stat.kind is "symlink" then
                give back {ok: no, entries: [], message: "Refusing symlinked ancestor directory."}
            end
            if not is_text(pcs_stat.kind) or pcs_stat.kind is not "directory" then
                give back {ok: no, entries: [], message: "Ancestor is not a directory."}
            end
            set pcs_real to path_realpath_safe(pcs_parent)
            if pcs_real is nothing then
                give back {ok: no, entries: [], message: "Cannot resolve ancestor directory."}
            end
            if path_same_file_safe(pcs_parent, pcs_real) is no then
                give back {ok: no, entries: [], message: "Ancestor identity changed while resolving."}
            end
            set pcs_entries to push(pcs_entries, {path: pcs_parent, real: pcs_real})
            set pcs_current to pcs_parent
            if pcs_parent is "/" then
                break
            end
        end
        if pcs_steps >= 4096 then
            give back {ok: no, entries: [], message: "Ancestor chain exceeds the maximum depth."}
        end
        give back {ok: yes, entries: pcs_entries, message: ""}
    end
    to path_chain_unchanged(snap)
        if not is_record(snap) or snap.ok is not yes or not is_list(snap.entries) then
            give back no
        end
        for each pcu_entry in snap.entries
            set pcu_stat to path_lstat_safe(pcu_entry.path)
            if pcu_stat is nothing then
                give back no
            end
            if pcu_stat.is_symlink is yes or pcu_stat.kind is "symlink" then
                give back no
            end
            if not is_text(pcu_stat.kind) or pcu_stat.kind is not "directory" then
                give back no
            end
            if path_realpath_safe(pcu_entry.path) is not pcu_entry.real then
                give back no
            end
            if path_same_file_safe(pcu_entry.path, pcu_entry.real) is no then
                give back no
            end
        end
        give back yes
    end
    to path_preflight_target(target)
        if not is_text(target) or trim(target) is "" then
            give back {ok: no, kind: "invalid", message: "no path given"}
        end
        if path_lexical_has_parent_traversal(target) is yes then
            give back {ok: no, kind: "special", message: "path contains a parent directory traversal"}
        end
        set ppt_norm to to_text(path.normalize(target))
        if path_prefix_sensitive(ppt_norm) is yes then
            give back {ok: no, kind: "special", message: "path is not a regular file"}
        end
        if path_has_symlink_ancestor(target) is yes then
            give back {ok: no, kind: "special", message: "path has a symlinked or non-directory ancestor"}
        end
        set ppt_parent to path_parent_snapshot(target)
        if ppt_parent.ok is no then
            give back {ok: no, kind: "missing_parent", message: ppt_parent.message}
        end
        set ppt_name_result to nothing
        try
            set ppt_name_result to path.filename(target)
        catch error
            give back {ok: no, kind: "invalid", message: "no file name given"}
        end
        if ppt_name_result is nothing then
            give back {ok: no, kind: "invalid", message: "no file name given"}
        end
        set ppt_name to to_text(ppt_name_result)
        if valid_leaf_name(ppt_name) is no then
            give back {ok: no, kind: "invalid", message: "invalid file name"}
        end
        set ppt_real to ppt_parent.real
        set ppt_canonical to join_path_text(ppt_real, ppt_name)
        if path_prefix_sensitive(ppt_canonical) is yes then
            give back {ok: no, kind: "special", message: "path is not a regular file"}
        end
        set ppt_chain to path_chain_snapshot(ppt_canonical)
        if ppt_chain.ok is no then
            give back {ok: no, kind: "special", message: "path has an unsafe ancestor chain"}
        end
        give back {ok: yes, kind: "", parent: ppt_real, name: ppt_name, canonical: ppt_canonical, chain: ppt_chain, parent_snap: ppt_parent, message: ""}
    end
    to path_info_for_child(info, name)
        if not is_record(info) or info.ok is not yes then
            give back {ok: no, kind: "invalid", message: "invalid path info"}
        end
        if valid_leaf_name(name) is no then
            give back {ok: no, kind: "invalid", message: "invalid file name"}
        end
        give back {ok: yes, kind: "", parent: info.parent, name: name, canonical: join_path_text(info.parent, name), chain: info.chain, parent_snap: info.parent_snap, message: ""}
    end
    to proc_fd_snapshot()
        set pfs_list to nothing
        try
            set pfs_list to path.list("/proc/self/fd")
        catch error
            give back nothing
        end
        if not is_list(pfs_list) then
            give back nothing
        end
        set pfs_out to []
        for each pfs_entry in pfs_list
            set pfs_text to to_text(pfs_entry)
            // path.list itself may briefly hold a directory fd that appears
            // in the listing and is already closed when it returns. Keep only
            // entries that still resolve now.
            set pfs_real to path_realpath_safe("/proc/self/fd/" + pfs_text)
            if pfs_real is not nothing then
                set pfs_out to push(pfs_out, pfs_text)
            end
        end
        give back pfs_out
    end
    to proc_fd_new_for_target(before, after, target_real)
        if not is_list(before) or not is_list(after) or not is_text(target_real) or target_real is "" then
            give back ""
        end
        set pfn_matches to []
        for each pfn_entry in after
            set pfn_text to to_text(pfn_entry)
            if not (pfn_text is in before) then
                set pfn_path to "/proc/self/fd/" + pfn_text
                set pfn_real to path_realpath_safe(pfn_path)
                if pfn_real is target_real and path_same_file_safe(pfn_path, target_real) is yes then
                    set pfn_matches to push(pfn_matches, pfn_text)
                end
            end
        end
        if length(pfn_matches) is not 1 then
            give back ""
        end
        give back pfn_matches[0]
    end
    to error_code_text(error)
        set ect_code to ""
        try
            if is_record(error) then
                set ect_value to error.code
                if is_text(ect_value) then
                    set ect_code to ect_value
                end
            end
        catch inner
            set ect_code to ""
        end
        if ect_code is not "" then
            give back ect_code
        end
        try
            set ect_message to to_text(error.message)
            if contains(lowercase(ect_message), "utf") then
                give back "invalid_utf8"
            end
        catch inner
        end
        give back ""
    end
    to read_handle_exact_text(handle, max_bytes, expected_size, fd_path, canonical)
        if not is_record(handle) then
            give back {ok: no, text: "", kind: "io", message: "cannot read file"}
        end
        if not is_number(max_bytes) or max_bytes < 0 then
            give back {ok: no, text: "", kind: "io", message: "read limit is invalid"}
        end
        if not is_number(expected_size) or expected_size < -1 then
            give back {ok: no, text: "", kind: "io", message: "cannot determine size of path"}
        end
        if expected_size > max_bytes then
            give back {ok: no, text: "", kind: "too_large", message: "file is too large (max " + to_text(max_bytes) + " bytes)"}
        end
        set rhet_lines to []
        set rhet_bytes to 0
        set rhet_keep to yes
        set rhet_post_real to ""
        set rhet_post_same to no
        set rhet_post_chain to yes
        while rhet_keep is yes
            if fd_path is not "" then
                set rhet_post_real to path_realpath_safe(fd_path)
                if path_same_file_safe(fd_path, canonical) is yes then
                    set rhet_post_same to yes
                else
                    set rhet_post_same to no
                end
                if rhet_post_real is not canonical or rhet_post_same is no then
                    set rhet_post_chain to no
                end
            end
            set rhet_line to nothing
            set rhet_line_error to nothing
            try
                set rhet_line to files.next_line(handle)
            catch error of Error rhet_err
                set rhet_line_error to rhet_err
                set rhet_keep to no
            end
            if rhet_line_error is not nothing then
                set rhet_code to error_code_text(rhet_line_error)
                if rhet_code is "invalid_utf8" then
                    give back {ok: no, text: "", kind: "invalid_utf8", message: "file is not valid UTF-8 text"}
                end
                give back {ok: no, text: "", kind: "io", message: "cannot read file"}
            end
            if rhet_keep is yes then
                if rhet_line is nothing then
                    set rhet_keep to no
                else
                    if not is_text(rhet_line) then
                        set rhet_line to to_text(rhet_line)
                    end
                    set rhet_line_bytes to text_byte_len(rhet_line)
                    if rhet_line_bytes < 0 then
                        give back {ok: no, text: "", kind: "invalid_utf8", message: "file is not valid UTF-8 text"}
                    end
                    set rhet_next_bytes to rhet_bytes + rhet_line_bytes
                    if length(rhet_lines) > 0 then
                        set rhet_next_bytes to rhet_next_bytes + 1
                    end
                    if rhet_next_bytes > max_bytes then
                        give back {ok: no, text: "", kind: "too_large", message: "file is too large (max " + to_text(max_bytes) + " bytes)"}
                    end
                    if expected_size >= 0 and rhet_next_bytes > expected_size then
                        give back {ok: no, text: "", kind: "changed", message: "file changed while reading"}
                    end
                    set rhet_lines to push(rhet_lines, rhet_line)
                    set rhet_bytes to rhet_next_bytes
                    if length(rhet_lines) > max_bytes + 1 then
                        give back {ok: no, text: "", kind: "too_large", message: "file is too large (max " + to_text(max_bytes) + " bytes)"}
                    end
                end
            end
        end
        set rhet_joined to join(rhet_lines, "\n")
        set rhet_joined_bytes to text_byte_len(rhet_joined)
        if expected_size < 0 then
            if rhet_joined_bytes <= max_bytes then
                give back {ok: yes, text: rhet_joined, kind: "", message: "", post_real: rhet_post_real, post_same: rhet_post_same, post_chain: rhet_post_chain}
            end
            give back {ok: no, text: "", kind: "too_large", message: "file is too large (max " + to_text(max_bytes) + " bytes)"}
        end
        if rhet_post_chain is no then
            give back {ok: no, text: "", kind: "changed", message: "file changed while reading"}
        end
        if rhet_joined_bytes is expected_size then
            give back {ok: yes, text: rhet_joined, kind: "", message: "", post_real: rhet_post_real, post_same: rhet_post_same, post_chain: rhet_post_chain}
        end
        if rhet_joined_bytes + 1 is expected_size then
            give back {ok: yes, text: rhet_joined + "\n", kind: "", message: "", post_real: rhet_post_real, post_same: rhet_post_same, post_chain: rhet_post_chain}
        end
        give back {ok: no, text: "", kind: "changed", message: "file changed while reading"}
    end
    to descriptor_anchor_open(dir)
        if not is_text(dir) or dir is "" then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Anchor directory is invalid."}
        end
        if path_has_symlink_ancestor(dir) is yes then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Anchor directory has a symlinked ancestor."}
        end
        set dao_real to path_realpath_safe(dir)
        if dao_real is nothing or dao_real is not dir then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Anchor directory is not canonical."}
        end
        set dao_stat to path_lstat_safe(dao_real)
        if dao_stat is nothing or dao_stat.is_symlink is yes or dao_stat.kind is not "directory" then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Anchor must be a non-symlink directory."}
        end
        if path_same_file_safe(dir, dao_real) is no then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Anchor directory changed while resolving."}
        end
        set dao_before to proc_fd_snapshot()
        if dao_before is nothing then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Cannot inspect directory descriptors: descriptor anchoring requires /proc/self/fd support."}
        end
        set dao_handle to nothing
        try
            set dao_handle to files.open_lines(dao_real)
        catch error
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Cannot open anchored directory."}
        end
        if dao_handle is nothing then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Cannot open anchored directory."}
        end
        set dao_after to proc_fd_snapshot()
        if dao_after is nothing then
            try
                files.close(dao_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Cannot inspect directory descriptors: descriptor anchoring requires /proc/self/fd support."}
        end
        set dao_fd to proc_fd_new_for_target(dao_before, dao_after, dao_real)
        if dao_fd is "" then
            try
                files.close(dao_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Cannot pin directory descriptor safely."}
        end
        set dao_fd_path to "/proc/self/fd/" + dao_fd
        if path_realpath_safe(dao_fd_path) is not dao_real then
            try
                files.close(dao_handle)
            catch close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", message: "Pinned directory changed identity."}
        end
        give back {ok: yes, handle: dao_handle, fd_path: dao_fd_path, dir: dao_real, message: ""}
    end
    to descriptor_anchor_close(anchor)
        if not is_record(anchor) or anchor.ok is not yes or anchor.handle is nothing then
            give back no
        end
        try
            files.close(anchor.handle)
        catch error
            give back no
        end
        give back yes
    end
    to descriptor_read_file(fd_path, canonical, max_bytes, expected_size, display)
        if not is_text(fd_path) or not is_text(canonical) then
            give back {ok: no, text: "", message: "Read path is invalid."}
        end
        if not is_number(expected_size) or expected_size < 0 then
            give back {ok: no, text: "", message: "Cannot determine size of path."}
        end
        if not is_number(max_bytes) or max_bytes < 0 or expected_size > max_bytes then
            give back {ok: no, text: "", message: "file is too large (max " + to_text(max_bytes) + " bytes)"}
        end
        set drf_pre to path_lstat_safe(canonical)
        if path_stat_is_regular(drf_pre) is no then
            give back {ok: no, text: "", message: "path is not a regular file"}
        end
        if drf_pre.size is not expected_size then
            give back {ok: no, text: "", message: "file changed while reading"}
        end
        set drf_before to proc_fd_snapshot()
        if drf_before is nothing then
            give back {ok: no, text: "", message: "cannot inspect open file descriptors: descriptor anchoring requires /proc/self/fd support"}
        end
        set drf_handle to nothing
        try
            set drf_handle to files.open_lines(fd_path)
        catch error
            give back {ok: no, text: "", message: "cannot open file for reading"}
        end
        if drf_handle is nothing then
            give back {ok: no, text: "", message: "cannot open file for reading"}
        end
        set drf_after to proc_fd_snapshot()
        if drf_after is nothing then
            try
                files.close(drf_handle)
            catch close_error
            end
            give back {ok: no, text: "", message: "cannot inspect open file descriptors: descriptor anchoring requires /proc/self/fd support"}
        end
        set drf_found to proc_fd_new_for_target(drf_before, drf_after, canonical)
        if drf_found is "" then
            try
                files.close(drf_handle)
            catch close_error
            end
            give back {ok: no, text: "", message: "cannot pin regular file descriptor safely"}
        end
        set drf_fd_path to "/proc/self/fd/" + drf_found
        if path_realpath_safe(drf_fd_path) is not canonical then
            try
                files.close(drf_handle)
            catch close_error
            end
            give back {ok: no, text: "", message: "file changed while opening"}
        end
        set drf_read to read_handle_exact_text(drf_handle, max_bytes, expected_size, drf_fd_path, canonical)
        set drf_post_stat to path_lstat_safe(canonical)
        try
            files.close(drf_handle)
        catch close_error
        end
        if drf_read.ok is no then
            give back {ok: no, text: "", message: drf_read.message}
        end
        set drf_text to drf_read.text
        if drf_read.post_real is not canonical or drf_read.post_same is no or drf_read.post_chain is no then
            give back {ok: no, text: "", message: "file changed while reading"}
        end
        if path_stat_is_regular(drf_post_stat) is no then
            give back {ok: no, text: "", message: "file changed while reading"}
        end
        if drf_post_stat.size is not expected_size then
            give back {ok: no, text: "", message: "file changed while reading"}
        end
        set drf_bytes to []
        try
            set drf_bytes to bytes.from_text(drf_text)
        catch error
            give back {ok: no, text: "", message: "file is not valid UTF-8 text"}
        end
        if length(drf_bytes) > max_bytes then
            give back {ok: no, text: "", message: "file is too large (max " + to_text(max_bytes) + " bytes)"}
        end
        if length(drf_bytes) is not expected_size then
            give back {ok: no, text: "", message: "file changed while reading"}
        end
        give back {ok: yes, text: drf_text, message: ""}
    end
    to anchored_read_regular(target, maximum)
        set arr_info to path_preflight_target(target)
        if arr_info.ok is no then
            if arr_info.kind is "missing_parent" then
                give back {ok: no, text: "", kind: "missing", canonical: "", message: "file does not exist"}
            end
            if arr_info.kind is "invalid" then
                give back {ok: no, text: "", kind: "io", canonical: "", message: "no path given"}
            end
            give back {ok: no, text: "", kind: "io", canonical: "", message: "path is not a regular file (" + arr_info.message + ")"}
        end
        if path_chain_unchanged(arr_info.chain) is no then
            give back {ok: no, text: "", kind: "io", canonical: "", message: "path changed while reading"}
        end
        set arr_anchor to descriptor_anchor_open(arr_info.parent)
        if arr_anchor.ok is no then
            give back {ok: no, text: "", kind: "io", canonical: "", message: arr_anchor.message}
        end
        set arr_path to arr_anchor.fd_path + "/" + arr_info.name
        set arr_pre to path_lstat_safe(arr_path)
        if arr_pre is nothing then
            descriptor_anchor_close(arr_anchor)
            give back {ok: no, text: "", kind: "missing", canonical: "", message: "file does not exist"}
        end
        if path_stat_is_regular(arr_pre) is no then
            descriptor_anchor_close(arr_anchor)
            give back {ok: no, text: "", kind: "io", canonical: "", message: "path is not a regular file"}
        end
        if not is_number(arr_pre.size) then
            descriptor_anchor_close(arr_anchor)
            give back {ok: no, text: "", kind: "io", canonical: "", message: "cannot determine file size"}
        end
        if arr_pre.size > maximum then
            descriptor_anchor_close(arr_anchor)
            give back {ok: no, text: "", kind: "too_large", canonical: "", message: "file is too large (max " + to_text(maximum) + " bytes)"}
        end
        if path_realpath_safe(arr_path) is not arr_info.canonical then
            descriptor_anchor_close(arr_anchor)
            give back {ok: no, text: "", kind: "io", canonical: "", message: "path changed while reading"}
        end
        set arr_result to descriptor_read_file(arr_path, arr_info.canonical, maximum, arr_pre.size, target)
        descriptor_anchor_close(arr_anchor)
        if arr_result.ok is no then
            give back {ok: no, text: "", kind: "io", canonical: "", message: arr_result.message}
        end
        if path_chain_unchanged(arr_info.chain) is no then
            give back {ok: no, text: "", kind: "io", canonical: "", message: "path changed while reading"}
        end
        if path_realpath_safe(arr_info.parent) is not arr_info.parent then
            give back {ok: no, text: "", kind: "io", canonical: "", message: "path changed while reading"}
        end
        set arr_post to path_lstat_safe(arr_info.canonical)
        if path_stat_is_regular(arr_post) is no or arr_post.size is not arr_pre.size then
            give back {ok: no, text: "", kind: "io", canonical: "", message: "path changed while reading"}
        end
        give back {ok: yes, text: arr_result.text, kind: "", canonical: arr_info.canonical, message: ""}
    end
    to anchored_create_exclusive_named(info, name, content)
        if not is_record(info) or info.ok is not yes then
            give back {ok: no, created: no, canonical: "", name: name, message: "invalid parent path"}
        end
        if valid_leaf_name(name) is no then
            give back {ok: no, created: no, canonical: "", name: name, message: "invalid file name"}
        end
        if not is_text(content) then
            give back {ok: no, created: no, canonical: "", name: name, message: "content is required"}
        end
        if path_chain_unchanged(info.chain) is no then
            give back {ok: no, created: no, canonical: "", name: name, message: "parent path changed"}
        end
        set ace_anchor to descriptor_anchor_open(info.parent)
        if ace_anchor.ok is no then
            give back {ok: no, created: no, canonical: "", name: name, message: ace_anchor.message}
        end
        set ace_path to ace_anchor.fd_path + "/" + name
        if path_lstat_safe(ace_path) is not nothing then
            descriptor_anchor_close(ace_anchor)
            give back {ok: no, created: no, canonical: "", name: name, message: "file already exists"}
        end
        if path_chain_unchanged(info.chain) is no then
            descriptor_anchor_close(ace_anchor)
            give back {ok: no, created: no, canonical: "", name: name, message: "parent path changed"}
        end
        set ace_created to no
        try
            if files.create_exclusive(ace_path, content, 384) is yes then
                set ace_created to yes
            end
        catch error
            set ace_created to no
        end
        if ace_created is no then
            descriptor_anchor_close(ace_anchor)
            give back {ok: no, created: no, canonical: "", name: name, message: "cannot create exclusive file"}
        end
        set ace_canonical to join_path_text(info.parent, name)
        set ace_size to 0
        try
            set ace_size to length(bytes.from_text(content))
        catch error
            set ace_size to -1
        end
        set ace_ok to no
        if ace_size >= 0 then
            set ace_read to descriptor_read_file(ace_path, ace_canonical, ace_size, ace_size, name)
            if ace_read.ok is yes and ace_read.text is content then
                set ace_ok to yes
            end
        end
        if ace_ok is no then
            try
                if path_stat_is_regular(path_lstat_safe(ace_path)) is yes then
                    files.delete(ace_path)
                end
            catch cleanup_error
            end
            descriptor_anchor_close(ace_anchor)
            give back {ok: no, created: no, canonical: "", name: name, message: "exclusive file verification failed"}
        end
        descriptor_anchor_close(ace_anchor)
        if path_chain_unchanged(info.chain) is no then
            give back {ok: no, created: no, canonical: "", name: name, message: "parent path changed"}
        end
        give back {ok: yes, created: yes, canonical: ace_canonical, name: name, message: ""}
    end
    to anchored_rename_name(info, src_name, dst_name, allow_overwrite)
        if not is_record(info) or info.ok is not yes then
            give back {ok: no, moved: no, message: "invalid parent path"}
        end
        if valid_leaf_name(src_name) is no or valid_leaf_name(dst_name) is no then
            give back {ok: no, moved: no, message: "invalid file name"}
        end
        if src_name is dst_name then
            give back {ok: no, moved: no, message: "source and destination are identical"}
        end
        if path_chain_unchanged(info.chain) is no then
            give back {ok: no, moved: no, message: "parent path changed"}
        end
        set arn_anchor to descriptor_anchor_open(info.parent)
        if arn_anchor.ok is no then
            give back {ok: no, moved: no, message: arn_anchor.message}
        end
        set arn_src to arn_anchor.fd_path + "/" + src_name
        set arn_dst to arn_anchor.fd_path + "/" + dst_name
        set arn_src_meta to path_lstat_safe(arn_src)
        if arn_src_meta is nothing then
            descriptor_anchor_close(arn_anchor)
            give back {ok: no, moved: no, message: "source is missing"}
        end
        if path_stat_is_regular(arn_src_meta) is no then
            descriptor_anchor_close(arn_anchor)
            give back {ok: no, moved: no, message: "refusing to rename non-regular or symlink source"}
        end
        set arn_dst_meta to path_lstat_safe(arn_dst)
        if arn_dst_meta is not nothing then
            if allow_overwrite is not yes then
                descriptor_anchor_close(arn_anchor)
                give back {ok: no, moved: no, message: "destination already exists"}
            end
            if path_stat_is_regular(arn_dst_meta) is no then
                descriptor_anchor_close(arn_anchor)
                give back {ok: no, moved: no, message: "refusing to overwrite non-regular or symlink destination"}
            end
        end
        if path_chain_unchanged(info.chain) is no then
            descriptor_anchor_close(arn_anchor)
            give back {ok: no, moved: no, message: "parent path changed"}
        end
        set arn_renamed to no
        try
            files.rename(arn_src, arn_dst)
            set arn_renamed to yes
        catch error of Error arn_problem
            descriptor_anchor_close(arn_anchor)
            give back {ok: no, moved: no, message: "cannot rename file: " + sanitize_display(arn_problem.message)}
        end
        if path_lstat_safe(arn_src) is not nothing then
            descriptor_anchor_close(arn_anchor)
            give back {ok: no, moved: yes, message: "rename source remained after rename"}
        end
        set arn_dst_post to path_lstat_safe(arn_dst)
        if path_stat_is_regular(arn_dst_post) is no then
            descriptor_anchor_close(arn_anchor)
            give back {ok: no, moved: yes, message: "rename destination is not a regular file"}
        end
        descriptor_anchor_close(arn_anchor)
        if path_chain_unchanged(info.chain) is no then
            give back {ok: no, moved: yes, message: "parent path changed during rename"}
        end
        give back {ok: yes, moved: yes, message: ""}
    end
    to anchored_delete_named(info, name)
        if not is_record(info) or info.ok is not yes then
            give back {ok: no, removed: no, message: "invalid parent path"}
        end
        if valid_leaf_name(name) is no then
            give back {ok: no, removed: no, message: "invalid file name"}
        end
        if path_chain_unchanged(info.chain) is no then
            give back {ok: no, removed: no, message: "parent path changed"}
        end
        set adn_anchor to descriptor_anchor_open(info.parent)
        if adn_anchor.ok is no then
            give back {ok: no, removed: no, message: adn_anchor.message}
        end
        set adn_path to adn_anchor.fd_path + "/" + name
        set adn_meta to path_lstat_safe(adn_path)
        if adn_meta is nothing then
            descriptor_anchor_close(adn_anchor)
            give back {ok: yes, removed: no, message: ""}
        end
        if path_stat_is_regular(adn_meta) is no then
            descriptor_anchor_close(adn_anchor)
            give back {ok: no, removed: no, message: "refusing to remove non-regular or symlink entry"}
        end
        if path_chain_unchanged(info.chain) is no then
            descriptor_anchor_close(adn_anchor)
            give back {ok: no, removed: no, message: "parent path changed"}
        end
        try
            files.delete(adn_path)
        catch error
            descriptor_anchor_close(adn_anchor)
            give back {ok: no, removed: no, message: "cannot remove file"}
        end
        if path_lstat_safe(adn_path) is not nothing then
            descriptor_anchor_close(adn_anchor)
            give back {ok: no, removed: no, message: "file remained after removal"}
        end
        descriptor_anchor_close(adn_anchor)
        if path_chain_unchanged(info.chain) is no then
            give back {ok: no, removed: yes, message: "parent path changed during removal"}
        end
        give back {ok: yes, removed: yes, message: ""}
    end
    to anchored_delete_target(target)
        set adt_info to path_preflight_target(target)
        if adt_info.ok is no then
            if adt_info.kind is "missing_parent" then
                give back {ok: yes, removed: no, message: ""}
            end
            give back {ok: no, removed: no, message: adt_info.message}
        end
        give back anchored_delete_named(adt_info, adt_info.name)
    end
    to path_leaf_regular_status(info)
        if not is_record(info) or info.ok is not yes then
            give back {ok: no, exists: no, regular: no, message: "invalid path"}
        end
        if path_chain_unchanged(info.chain) is no then
            give back {ok: no, exists: no, regular: no, message: "parent path changed"}
        end
        set plrs_anchor to descriptor_anchor_open(info.parent)
        if plrs_anchor.ok is no then
            give back {ok: no, exists: no, regular: no, message: plrs_anchor.message}
        end
        set plrs_path to plrs_anchor.fd_path + "/" + info.name
        set plrs_meta to path_lstat_safe(plrs_path)
        descriptor_anchor_close(plrs_anchor)
        if plrs_meta is nothing then
            give back {ok: yes, exists: no, regular: no, meta: nothing, message: ""}
        end
        if path_stat_is_regular(plrs_meta) is yes then
            give back {ok: yes, exists: yes, regular: yes, meta: plrs_meta, message: ""}
        end
        give back {ok: yes, exists: yes, regular: no, meta: plrs_meta, message: "path is not a regular file"}
    end
    to cleanup_orphan_temps(info, base_name)
        if not is_record(info) or info.ok is not yes then
            give back nothing
        end
        if path_chain_unchanged(info.chain) is no then
            give back nothing
        end
        set cot_names to []
        try
            set cot_names to path.list(info.parent)
        catch error
            give back nothing
        end
        set cot_prefixes to [bounded_sibling_stem(base_name, ".tmp.", SIBLING_TAIL_RESERVE), bounded_sibling_stem(base_name, BACKUP_SUFFIX + ".tmp.", SIBLING_TAIL_RESERVE)]
        for each cot_name in cot_names
            set cot_match to no
            for each cot_prefix in cot_prefixes
                if starts_with(cot_name, cot_prefix) then
                    set cot_match to yes
                end
            end
            if cot_match is yes then
                set cot_rest to ""
                for each cot_prefix in cot_prefixes
                    if starts_with(cot_name, cot_prefix) then
                        set cot_rest to text.slice(cot_name, length(cot_prefix), length(cot_name) - length(cot_prefix))
                    end
                end
                set cot_pid to 0
                set cot_dot to text.index_of(cot_rest, ".")
                if cot_dot is not nothing then
                    if cot_dot > 0 then
                        set cot_pid to numeric_or(text.slice(cot_rest, 0, cot_dot), 0)
                    end
                else
                    set cot_pid to numeric_or(cot_rest, 0)
                end
                set cot_stale to yes
                if cot_pid > 0 then
                    if cot_pid is current_pid() then
                        set cot_stale to no
                    else if pid_alive(cot_pid, "/proc") is yes then
                        set cot_stale to no
                    end
                end
                if cot_stale is yes then
                    set cot_child to path_info_for_child(info, cot_name)
                    if cot_child.ok is yes then
                        anchored_delete_named(info, cot_name)
                    end
                end
            end
        end
        give back nothing
    end
    to atomic_cleanup_delete(info, name)
        if is_record(info) and info.ok is yes and is_text(name) and name is not "" then
            anchored_delete_named(info, name)
        end
        give back nothing
    end
    to atomic_write_file(target, content)
        if not is_text(target) or trim(target) is "" then
            give back {ok: no, canonical: "", message: "no path given"}
        end
        if not is_text(content) then
            give back {ok: no, canonical: "", message: "content is required"}
        end
        set awf_info to path_preflight_target(target)
        if awf_info.ok is no then
            give back {ok: no, canonical: "", message: "path is not a regular file (" + awf_info.message + ")"}
        end
        set awf_leaf to path_leaf_regular_status(awf_info)
        if awf_leaf.ok is no then
            give back {ok: no, canonical: "", message: awf_leaf.message}
        end
        if awf_leaf.exists is yes and awf_leaf.regular is no then
            give back {ok: no, canonical: "", message: "path is not a regular file"}
        end
        cleanup_orphan_temps(awf_info, awf_info.name)
        set awf_now to time.now()
        set awf_pid to current_pid()
        set awf_stem to bounded_sibling_stem(awf_info.name, ".tmp.", SIBLING_TAIL_RESERVE)
        set awf_seed to awf_stem + to_text(awf_pid) + "." + to_text(awf_now.seconds) + "." + to_text(awf_now.nanoseconds)
        set awf_temp_name to ""
        set awf_attempt to 0
        while awf_attempt < 100 and awf_temp_name is ""
            set awf_candidate_name to awf_seed
            if awf_attempt > 0 then
                set awf_candidate_name to awf_seed + "-" + to_text(awf_attempt)
            end
            set awf_created to anchored_create_exclusive_named(awf_info, awf_candidate_name, content)
            if awf_created.ok is yes then
                set awf_temp_name to awf_candidate_name
            else if awf_created.message is not "file already exists" then
                give back {ok: no, canonical: "", message: awf_created.message}
            end
            set awf_attempt to awf_attempt + 1
        end
        if awf_temp_name is "" then
            give back {ok: no, canonical: "", message: "no unique temporary path available"}
        end
        set awf_recheck to path_leaf_regular_status(awf_info)
        if awf_recheck.ok is no or (awf_recheck.exists is yes and awf_recheck.regular is no) then
            atomic_cleanup_delete(awf_info, awf_temp_name)
            give back {ok: no, canonical: "", message: "destination path changed before commit"}
        end
        set awf_renamed to anchored_rename_name(awf_info, awf_temp_name, awf_info.name, yes)
        if awf_renamed.ok is no then
            atomic_cleanup_delete(awf_info, awf_temp_name)
            give back {ok: no, canonical: "", message: awf_renamed.message}
        end
        set awf_verify to anchored_read_regular(target, length(bytes.from_text(content)))
        if awf_verify.ok is no or awf_verify.text is not content then
            give back {ok: no, canonical: awf_info.canonical, message: "written file verification failed"}
        end
        give back {ok: yes, canonical: awf_info.canonical, message: ""}
    end
    to read_proc_text_bounded(path, maximum)
        if not is_text(path) then
            give back {ok: no, text: "", kind: "io", message: "no path given"}
        end
        if trim(path) is "" then
            give back {ok: no, text: "", kind: "io", message: "no path given"}
        end
        set rtb_pre to safe_lstat(path)
        if rtb_pre is nothing then
            give back {ok: no, text: "", kind: "missing", message: "file does not exist"}
        end
        if metadata_is_regular(rtb_pre) is no then
            give back {ok: no, text: "", kind: "io", message: "path is not a regular file"}
        end
        if is_number(rtb_pre.size) then
            if rtb_pre.size > maximum then
                give back {ok: no, text: "", kind: "too_large", message: "file is too large (max " + to_text(maximum) + " bytes)"}
            end
        end
        set rtb_handle to nothing
        try
            set rtb_handle to files.open_lines(path)
        catch error of Error problem
            give back {ok: no, text: "", kind: "io", message: sanitize_display(problem.message)}
        end
        if rtb_handle is nothing then
            give back {ok: no, text: "", kind: "io", message: "cannot open file for reading"}
        end
        set rtb_expected to rtb_pre.size
        if not is_number(rtb_expected) or rtb_expected <= 0 then
            set rtb_expected to -1
        end
        set rtb_read to read_handle_exact_text(rtb_handle, maximum, rtb_expected, "", "")
        try
            files.close(rtb_handle)
        catch close_error
        end
        if rtb_read.ok is no then
            set rtb_kind_stream to "io"
            if rtb_read.kind is "too_large" then
                set rtb_kind_stream to "too_large"
            end
            give back {ok: no, text: "", kind: rtb_kind_stream, message: rtb_read.message}
        end
        set rtb_post to safe_lstat(path)
        if metadata_is_regular(rtb_post) is no then
            give back {ok: no, text: "", kind: "io", message: "path is not a regular file"}
        end
        if is_number(rtb_pre.size) and rtb_pre.size > 0 and rtb_post.size is not rtb_pre.size then
            give back {ok: no, text: "", kind: "io", message: "file changed while reading"}
        end
        give back {ok: yes, text: rtb_read.text, kind: "", message: ""}
    end
    to read_text_bounded(target, maximum)
        set rtb_result to anchored_read_regular(target, maximum)
        if rtb_result.ok is yes then
            give back {ok: yes, text: rtb_result.text, kind: "", message: ""}
        end
        set rtb_kind to "io"
        if rtb_result.kind is "missing" then
            set rtb_kind to "missing"
        else if rtb_result.kind is "too_large" then
            set rtb_kind to "too_large"
        end
        give back {ok: no, text: "", kind: rtb_kind, message: rtb_result.message}
    end
    to read_text_status(path)
        set rts_bounded to read_proc_text_bounded(path, MAX_PROC_BYTES)
        give back {ok: rts_bounded.ok, text: rts_bounded.text, message: rts_bounded.message}
    end
    to json_within_budget(jb_text, jb_depth_limit, jb_nodes_limit)
        if not is_text(jb_text) then
            give back no
        end
        if jb_depth_limit <= 0 or jb_nodes_limit <= 0 then
            give back no
        end
        set jb_bytes to []
        try
            set jb_bytes to bytes.from_text(jb_text)
        catch error
            give back no
        end
        set jb_total to length(jb_bytes)
        set jb_i to 0
        set jb_depth to 0
        set jb_nodes to 0
        set jb_in_string to no
        set jb_escaped to no
        while jb_i < jb_total
            set jb_ch to jb_bytes[jb_i]
            if jb_in_string is yes then
                if jb_escaped is yes then
                    set jb_escaped to no
                else if jb_ch is 92 then
                    set jb_escaped to yes
                else if jb_ch is 34 then
                    set jb_in_string to no
                end
            else
                if jb_ch is 34 then
                    set jb_in_string to yes
                    set jb_nodes to jb_nodes + 1
                    if jb_nodes > jb_nodes_limit then
                        give back no
                    end
                else if jb_ch is 123 or jb_ch is 91 then
                    set jb_depth to jb_depth + 1
                    if jb_depth > jb_depth_limit then
                        give back no
                    end
                    set jb_nodes to jb_nodes + 1
                    if jb_nodes > jb_nodes_limit then
                        give back no
                    end
                else if jb_ch is 125 or jb_ch is 93 then
                    set jb_depth to jb_depth - 1
                    if jb_depth < 0 then
                        give back no
                    end
                else if jb_ch is 44 or jb_ch is 58 then
                    set jb_nodes to jb_nodes + 1
                    if jb_nodes > jb_nodes_limit then
                        give back no
                    end
                end
            end
            set jb_i to jb_i + 1
        end
        if jb_in_string is yes or jb_depth is not 0 then
            give back no
        end
        give back yes
    end
    to path_is_directory(target)
        if not is_text(target) or trim(target) is "" then
            give back no
        end
        if path_has_symlink_ancestor(target) is yes then
            give back no
        end
        set pid_meta to path_lstat_safe(target)
        if pid_meta is nothing then
            give back no
        end
        if pid_meta.is_symlink is yes or pid_meta.kind is "symlink" then
            give back no
        end
        if pid_meta.kind is "directory" then
            give back yes
        end
        give back no
    end
    to path_prefix_sensitive(value)
        if not is_text(value) then
            give back no
        end
        if value is "/dev" or starts_with(value, "/dev/") then
            give back yes
        end
        if value is "/proc" or starts_with(value, "/proc/") then
            give back yes
        end
        if value is "/sys" or starts_with(value, "/sys/") then
            give back yes
        end
        give back no
    end
    to path_is_special_device(target)
        if not is_text(target) or trim(target) is "" then
            give back no
        end
        set psd_normalized to to_text(path.normalize(target))
        if path_prefix_sensitive(psd_normalized) is yes then
            give back yes
        end
        if path_has_symlink_ancestor(target) is yes then
            give back yes
        end
        set psd_resolved to resolve_real_quiet(target)
        if path_prefix_sensitive(psd_resolved) is yes then
            give back yes
        end
        set psd_meta to path_lstat_safe(target)
        if psd_meta is not nothing then
            if metadata_is_regular(psd_meta) is no then
                give back yes
            end
        end
        set psd_parent to path_parent_snapshot(target)
        if psd_parent.ok is yes then
            if path_prefix_sensitive(psd_parent.real) is yes then
                give back yes
            end
        else
            if is_text(psd_parent.message) and contains(psd_parent.message, "symlink") then
                give back yes
            end
        end
        give back no
    end
    to is_bidi_control(value)
        if value is bytes.text([216, 156]) then
            give back yes
        end
        if value is bytes.text([226, 128, 142]) then
            give back yes
        end
        if value is bytes.text([226, 128, 143]) then
            give back yes
        end
        if value is bytes.text([226, 128, 170]) then
            give back yes
        end
        if value is bytes.text([226, 128, 171]) then
            give back yes
        end
        if value is bytes.text([226, 128, 172]) then
            give back yes
        end
        if value is bytes.text([226, 128, 173]) then
            give back yes
        end
        if value is bytes.text([226, 128, 174]) then
            give back yes
        end
        if value is bytes.text([226, 129, 166]) then
            give back yes
        end
        if value is bytes.text([226, 129, 167]) then
            give back yes
        end
        if value is bytes.text([226, 129, 168]) then
            give back yes
        end
        if value is bytes.text([226, 129, 169]) then
            give back yes
        end
        if value is bytes.text([239, 187, 191]) then
            give back yes
        end
        give back no
    end
    to two_hex(value)
        set th_digits to "0123456789abcdef"
        set th_high to math.floor(value / 16) mod 16
        set th_low to value mod 16
        give back text.slice(th_digits, th_high, 1) + text.slice(th_digits, th_low, 1)
    end
    to four_hex(value)
        set fh_high to math.floor(value / 256) mod 256
        set fh_low to value mod 256
        give back two_hex(fh_high) + two_hex(fh_low)
    end
    to json_control_escape(value)
        set jce_backslash to bytes.text([92])
        set jce_bytes to bytes.from_text(value)
        if length(jce_bytes) is 1 then
            set jce_byte to jce_bytes[0]
            if jce_byte < 32 or jce_byte is 127 then
                give back jce_backslash + "u00" + two_hex(jce_byte)
            end
        end
        if length(jce_bytes) is 2 then
            if jce_bytes[0] is 194 and jce_bytes[1] >= 128 and jce_bytes[1] <= 159 then
                give back jce_backslash + "u00" + two_hex(jce_bytes[1])
            end
        end
        if value is bytes.text([216, 156]) then
            give back jce_backslash + "u061c"
        end
        if value is bytes.text([226, 128, 142]) then
            give back jce_backslash + "u200e"
        end
        if value is bytes.text([226, 128, 143]) then
            give back jce_backslash + "u200f"
        end
        if value is bytes.text([226, 128, 170]) then
            give back jce_backslash + "u202a"
        end
        if value is bytes.text([226, 128, 171]) then
            give back jce_backslash + "u202b"
        end
        if value is bytes.text([226, 128, 172]) then
            give back jce_backslash + "u202c"
        end
        if value is bytes.text([226, 128, 173]) then
            give back jce_backslash + "u202d"
        end
        if value is bytes.text([226, 128, 174]) then
            give back jce_backslash + "u202e"
        end
        if value is bytes.text([226, 129, 166]) then
            give back jce_backslash + "u2066"
        end
        if value is bytes.text([226, 129, 167]) then
            give back jce_backslash + "u2067"
        end
        if value is bytes.text([226, 129, 168]) then
            give back jce_backslash + "u2068"
        end
        if value is bytes.text([226, 129, 169]) then
            give back jce_backslash + "u2069"
        end
        if value is bytes.text([239, 187, 191]) then
            give back jce_backslash + "ufeff"
        end
        give back ""
    end
    to bidi_escape_code(second, third)
        if second is 128 and third is 142 then
            give back "u200e"
        end
        if second is 128 and third is 143 then
            give back "u200f"
        end
        if second is 128 and third is 170 then
            give back "u202a"
        end
        if second is 128 and third is 171 then
            give back "u202b"
        end
        if second is 128 and third is 172 then
            give back "u202c"
        end
        if second is 128 and third is 173 then
            give back "u202d"
        end
        if second is 128 and third is 174 then
            give back "u202e"
        end
        if second is 129 and third is 166 then
            give back "u2066"
        end
        if second is 129 and third is 167 then
            give back "u2067"
        end
        if second is 129 and third is 168 then
            give back "u2068"
        end
        if second is 129 and third is 169 then
            give back "u2069"
        end
        give back ""
    end
    to utf8_sequence_width(ub_bytes, ub_index)
        set ub_len to length(ub_bytes)
        if ub_index >= ub_len then
            give back 1
        end
        set ub_b0 to ub_bytes[ub_index]
        if ub_b0 < 128 then
            give back 1
        end
        if ub_b0 >= 194 and ub_b0 <= 223 then
            if ub_index + 1 < ub_len then
                set ub_b1 to ub_bytes[ub_index + 1]
                if ub_b1 >= 128 and ub_b1 <= 191 then
                    give back 2
                end
            end
            give back 1
        end
        if ub_b0 >= 224 and ub_b0 <= 239 then
            if ub_index + 2 < ub_len then
                set ub_b1 to ub_bytes[ub_index + 1]
                set ub_b2 to ub_bytes[ub_index + 2]
                if ub_b1 >= 128 and ub_b1 <= 191 and ub_b2 >= 128 and ub_b2 <= 191 then
                    if ub_b0 is 224 and ub_b1 < 160 then
                        give back 1
                    end
                    if ub_b0 is 237 and ub_b1 > 159 then
                        give back 1
                    end
                    give back 3
                end
            end
            give back 1
        end
        if ub_b0 >= 240 and ub_b0 <= 244 then
            if ub_index + 3 < ub_len then
                set ub_b1 to ub_bytes[ub_index + 1]
                set ub_b2 to ub_bytes[ub_index + 2]
                set ub_b3 to ub_bytes[ub_index + 3]
                if ub_b1 >= 128 and ub_b1 <= 191 and ub_b2 >= 128 and ub_b2 <= 191 and ub_b3 >= 128 and ub_b3 <= 191 then
                    if ub_b0 is 240 and ub_b1 < 144 then
                        give back 1
                    end
                    if ub_b0 is 244 and ub_b1 > 143 then
                        give back 1
                    end
                    give back 4
                end
            end
            give back 1
        end
        give back 1
    end
    to hidden_separator_or_tag(bytes_value, index, width)
        if width is 3 then
            set hs_b0 to bytes_value[index]
            set hs_b1 to bytes_value[index + 1]
            set hs_b2 to bytes_value[index + 2]
            if hs_b0 is 226 and hs_b1 is 128 then
                if hs_b2 is 168 or hs_b2 is 169 then
                    give back yes
                end
            end
            if hs_b0 is 226 then
                if bidi_escape_code(hs_b1, hs_b2) is not "" then
                    give back yes
                end
            end
            if hs_b0 is 239 and hs_b1 is 187 and hs_b2 is 191 then
                give back yes
            end
            give back no
        end
        if width is 2 then
            set hs_b0 to bytes_value[index]
            set hs_b1 to bytes_value[index + 1]
            if hs_b0 is 194 and hs_b1 >= 128 and hs_b1 <= 159 then
                give back yes
            end
            if hs_b0 is 216 and hs_b1 is 156 then
                give back yes
            end
            give back no
        end
        if width is 4 then
            set hs_b0 to bytes_value[index]
            set hs_b1 to bytes_value[index + 1]
            set hs_b2 to bytes_value[index + 2]
            if hs_b0 is 243 and hs_b1 is 160 then
                if hs_b2 is 128 or hs_b2 is 129 then
                    give back yes
                end
            end
            give back no
        end
        give back no
    end
    to escape_json_sequence(bytes_value, index, width)
        set ejs_backslash to bytes.text([92])
        set ejs_b0 to bytes_value[index]
        if width is 1 then
            if ejs_b0 < 32 or ejs_b0 is 127 then
                give back ejs_backslash + "u00" + two_hex(ejs_b0)
            end
            if ejs_b0 >= 128 and ejs_b0 <= 159 then
                give back ejs_backslash + "u00" + two_hex(ejs_b0)
            end
            if ejs_b0 >= 128 then
                give back ejs_backslash + "ufffd"
            end
            give back ""
        end
        if width is 2 then
            set ejs_b1 to bytes_value[index + 1]
            if ejs_b0 is 194 and ejs_b1 >= 128 and ejs_b1 <= 159 then
                give back ejs_backslash + "u00" + two_hex(ejs_b1)
            end
            if ejs_b0 is 216 and ejs_b1 is 156 then
                give back ejs_backslash + "u061c"
            end
            give back ""
        end
        if width is 3 then
            set ejs_b1 to bytes_value[index + 1]
            set ejs_b2 to bytes_value[index + 2]
            if ejs_b0 is 226 then
                if ejs_b1 is 128 then
                    if ejs_b2 is 168 then
                        give back ejs_backslash + "u2028"
                    end
                    if ejs_b2 is 169 then
                        give back ejs_backslash + "u2029"
                    end
                end
                set ejs_bidi to bidi_escape_code(ejs_b1, ejs_b2)
                if ejs_bidi is not "" then
                    give back ejs_backslash + ejs_bidi
                end
            end
            if ejs_b0 is 239 and ejs_b1 is 187 and ejs_b2 is 191 then
                give back ejs_backslash + "ufeff"
            end
            give back ""
        end
        if width is 4 then
            set ejs_b1 to bytes_value[index + 1]
            set ejs_b2 to bytes_value[index + 2]
            set ejs_b3 to bytes_value[index + 3]
            if ejs_b0 is 243 and ejs_b1 is 160 then
                if ejs_b2 is 128 or ejs_b2 is 129 then
                    set ejs_offset to (ejs_b2 - 128) * 64 + (ejs_b3 - 128)
                    give back ejs_backslash + "u" + "db40" + ejs_backslash + "u" + "dc" + two_hex(ejs_offset)
                end
            end
            give back ""
        end
        give back ""
    end
    to escape_json_controls(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set ejc_bytes to bytes.from_text(value)
        set ejc_length to length(ejc_bytes)
        set ejc_out to []
        set ejc_pending to []
        set ejc_buffer to []
        set ejc_index to 0
        while ejc_index < ejc_length
            set ejc_width to utf8_sequence_width(ejc_bytes, ejc_index)
            set ejc_escape to escape_json_sequence(ejc_bytes, ejc_index, ejc_width)
            if ejc_escape is "" then
                set ejc_step to 0
                while ejc_step < ejc_width
                    set ejc_buffer to push(ejc_buffer, ejc_bytes[ejc_index + ejc_step])
                    set ejc_step to ejc_step + 1
                end
            else
                if length(ejc_buffer) > 0 then
                    set ejc_pending to push(ejc_pending, bytes.text(ejc_buffer))
                    set ejc_buffer to []
                end
                set ejc_pending to push(ejc_pending, ejc_escape)
            end
            if length(ejc_buffer) >= 256 then
                set ejc_pending to push(ejc_pending, bytes.text(ejc_buffer))
                set ejc_buffer to []
            end
            if length(ejc_pending) >= 256 then
                set ejc_out to push(ejc_out, join(ejc_pending, ""))
                set ejc_pending to []
            end
            set ejc_index to ejc_index + ejc_width
        end
        if length(ejc_buffer) > 0 then
            set ejc_pending to push(ejc_pending, bytes.text(ejc_buffer))
        end
        if length(ejc_pending) > 0 then
            set ejc_out to push(ejc_out, join(ejc_pending, ""))
        end
        give back join(ejc_out, "")
    end
    to safe_json(value)
        give back escape_json_controls(json.stringify(value))
    end
    to sanitize_display(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set sd_bytes to bytes.from_text(value)
        set sd_length to length(sd_bytes)
        set sd_out to []
        set sd_buffer to []
        set sd_index to 0
        while sd_index < sd_length
            set sd_width to utf8_sequence_width(sd_bytes, sd_index)
            set sd_byte to sd_bytes[sd_index]
            set sd_keep to yes
            if sd_width is 1 then
                if sd_byte < 32 then
                    set sd_byte to 32
                else if sd_byte is 127 then
                    set sd_keep to no
                else if sd_byte >= 128 then
                    set sd_keep to no
                end
            else
                if hidden_separator_or_tag(sd_bytes, sd_index, sd_width) is yes then
                    set sd_keep to no
                end
            end
            if sd_keep is yes then
                set sd_step to 0
                while sd_step < sd_width
                    set sd_next_byte to sd_bytes[sd_index + sd_step]
                    if sd_step is 0 then
                        set sd_next_byte to sd_byte
                    end
                    set sd_buffer to push(sd_buffer, sd_next_byte)
                    set sd_step to sd_step + 1
                end
            end
            if length(sd_buffer) >= 256 then
                set sd_out to push(sd_out, bytes.text(sd_buffer))
                set sd_buffer to []
            end
            set sd_index to sd_index + sd_width
        end
        if length(sd_buffer) > 0 then
            set sd_out to push(sd_out, bytes.text(sd_buffer))
        end
        give back join(sd_out, "")
    end
    to sanitize_output(value)
        if not is_text(value) then
            give back to_text(value)
        end
        set so_lines to text.split(value, "\n")
        set so_clean to []
        for each so_line in so_lines
            set so_clean to push(so_clean, sanitize_display(so_line))
        end
        give back join(so_clean, "\n")
    end
    to sanitize_texts(values)
        set st_clean to []
        if not is_list(values) then
            give back st_clean
        end
        for each st_value in values
            set st_clean to push(st_clean, sanitize_display(st_value))
        end
        give back st_clean
    end
    to normalize_tags(tags)
        set nt_clean to []
        if not is_list(tags) then
            give back nt_clean
        end
        set nt_wrapped to []
        set nt_index to 0
        for each nt_tag in tags
            if is_text(nt_tag) then
                set nt_value to lowercase(trim(nt_tag))
                if nt_value is not "" then
                    set nt_wrapped to push(nt_wrapped, {tag: nt_value, idx: nt_index})
                end
            end
            set nt_index to nt_index + 1
        end
        if length(nt_wrapped) <= 1 then
            for each nt_single in nt_wrapped
                set nt_clean to push(nt_clean, nt_single.tag)
            end
            give back nt_clean
        end
        set nt_sorted to sort(nt_wrapped, "tag")
        set nt_entries to []
        set nt_group_tag to ""
        set nt_group_first to yes
        set nt_group_min to 0
        for each nt_item in nt_sorted
            if nt_group_first is yes or nt_item.tag is not nt_group_tag then
                if nt_group_first is no then
                    set nt_entries to push(nt_entries, {tag: nt_group_tag, idx: nt_group_min})
                end
                set nt_group_tag to nt_item.tag
                set nt_group_min to nt_item.idx
                set nt_group_first to no
            else if nt_item.idx < nt_group_min then
                set nt_group_min to nt_item.idx
            end
        end
        if nt_group_first is no then
            set nt_entries to push(nt_entries, {tag: nt_group_tag, idx: nt_group_min})
        end
        set nt_ordered to sort(nt_entries, "idx")
        for each nt_entry in nt_ordered
            set nt_clean to push(nt_clean, nt_entry.tag)
        end
        give back nt_clean
    end
    to normalize_tags_checked(tags)
        if not is_list(tags) then
            give back {ok: yes, tags: [], message: ""}
        end
        if length(tags) > MAX_TAGS_PER_TASK then
            give back {ok: no, tags: [], message: "Too many tags (max " + to_text(MAX_TAGS_PER_TASK) + ")."}
        end
        for each ntc_tag in tags
            if is_text(ntc_tag) then
                if text_byte_len(ntc_tag) > MAX_TAG_BYTES then
                    give back {ok: no, tags: [], message: "Tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes)."}
                end
                set ntc_clean to lowercase(trim(ntc_tag))
                if ntc_clean is not "" then
                    if text_byte_len(ntc_clean) > MAX_TAG_BYTES then
                        give back {ok: no, tags: [], message: "Tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes)."}
                    end
                end
            end
        end
        set ntc_normalized to normalize_tags(tags)
        if length(ntc_normalized) > MAX_TAGS_PER_TASK then
            give back {ok: no, tags: [], message: "Too many tags (max " + to_text(MAX_TAGS_PER_TASK) + ")."}
        end
        give back {ok: yes, tags: ntc_normalized, message: ""}
    end
    to valid_timestamp(value)
        if not is_number(value) then
            give back nothing
        end
        if value < MIN_TIMESTAMP then
            give back nothing
        end
        if value > MAX_TIMESTAMP then
            give back nothing
        end
        try
            if floor(value) is not value then
                give back nothing
            end
        catch error
            give back nothing
        end
        give back value
    end
    to valid_task_id(value)
        if not is_number(value) then
            give back nothing
        end
        if value < 1 then
            give back nothing
        end
        if value > MAX_TASK_ID then
            give back nothing
        end
        try
            if floor(value) is not value then
                give back nothing
            end
        catch error
            give back nothing
        end
        give back value
    end
    to next_id_candidate(value)
        if value >= MAX_TASK_ID then
            give back 1
        end
        give back value + 1
    end
    to free_task_id(candidate, seen_ids)
        set fti_id to candidate
        if not is_number(fti_id) then
            set fti_id to 1
        end
        if fti_id < 1 or fti_id > MAX_TASK_ID then
            set fti_id to 1
        end
        while fti_id is in seen_ids
            set fti_id to next_id_candidate(fti_id)
        end
        give back fti_id
    end
    to sorted_id_contains(ids, target)
        set sic_low to 0
        set sic_high to length(ids) - 1
        while sic_low <= sic_high
            set sic_mid to math.floor((sic_low + sic_high) / 2)
            set sic_value to ids[sic_mid]
            if sic_value is target then
                give back yes
            end
            if sic_value < target then
                set sic_low to sic_mid + 1
            else
                set sic_high to sic_mid - 1
            end
        end
        give back no
    end
    to sorted_id_lower_bound(ids, target)
        set silb_low to 0
        set silb_high to length(ids) - 1
        set silb_result to length(ids)
        while silb_low <= silb_high
            set silb_mid to math.floor((silb_low + silb_high) / 2)
            if ids[silb_mid] < target then
                set silb_low to silb_mid + 1
            else
                set silb_result to silb_mid
                set silb_high to silb_mid - 1
            end
        end
        give back silb_result
    end
    to first_free_id(candidate, kept_ids)
        set nfi_id to candidate
        if not is_number(nfi_id) then
            set nfi_id to 1
        end
        if nfi_id < 1 or nfi_id > MAX_TASK_ID then
            set nfi_id to 1
        end
        set nfi_len to length(kept_ids)
        if nfi_len is 0 then
            give back nfi_id
        end
        set nfi_steps to 0
        while nfi_steps <= nfi_len
            set nfi_idx to sorted_id_lower_bound(kept_ids, nfi_id)
            if nfi_idx >= nfi_len then
                give back nfi_id
            end
            if kept_ids[nfi_idx] is not nfi_id then
                give back nfi_id
            end
            while nfi_idx < nfi_len and kept_ids[nfi_idx] is nfi_id
                set nfi_id to next_id_candidate(nfi_id)
                set nfi_idx to nfi_idx + 1
                set nfi_steps to nfi_steps + 1
                if nfi_steps > nfi_len then
                    give back nfi_id
                end
            end
            if nfi_idx < nfi_len then
                if kept_ids[nfi_idx] is not nfi_id then
                    give back nfi_id
                end
            else if nfi_id > kept_ids[nfi_len - 1] then
                give back nfi_id
            end
        end
        give back nfi_id
    end
    to reidentified_task(task, id)
        give back {id: id, title: task.title, done: task.done, tags: task.tags, created: task.created, deadline: task.deadline, completed: task.completed}
    end
    to normalize_task(raw, fallback_id)
        if not is_record(raw) then
            give back {id: fallback_id, title: "(untitled)", done: no, tags: [], created: 0, deadline: nothing, completed: nothing}
        end
        set id to fallback_id
        set raw_id to valid_task_id(raw.id)
        if raw_id is not nothing then
            set id to raw_id
        end
        set title to "(untitled)"
        if is_text(raw.title) then
            if trim(raw.title) is not "" then
                set title to trim(raw.title)
            end
        end
        set done to no
        if raw.done is yes then
            set done to yes
        end
        set tags to []
        if is_list(raw.tags) then
            set tags to normalize_tags(raw.tags)
        end
        set created to 0
        set raw_created to valid_timestamp(raw.created)
        if raw_created is not nothing then
            set created to raw_created
        end
        set deadline to valid_timestamp(raw.deadline)
        set completed to valid_timestamp(raw.completed)
        give back {id: id, title: title, done: done, tags: tags, created: created, deadline: deadline, completed: completed}
    end
    to normalize_store(raw)
        if not is_record(raw) then
            give back empty_store()
        end
        set ns_rows to []
        set ns_max to 0
        if is_list(raw.tasks) then
            set ns_index to 0
            for each ns_item in raw.tasks
                set ns_task to normalize_task(ns_item, 0)
                set ns_requested to ns_task.id
                set ns_needs_new to no
                if ns_requested < 1 then
                    set ns_needs_new to yes
                else if ns_requested > ns_max then
                    set ns_max to ns_requested
                end
                set ns_rows to push(ns_rows, {index: ns_index, requested_id: ns_requested, needs_new: ns_needs_new, duplicate: no, task: ns_task})
                set ns_index to ns_index + 1
            end
        end
        set ns_valid to []
        for each ns_row in ns_rows
            if ns_row.needs_new is no then
                set ns_valid to push(ns_valid, ns_row)
            end
        end
        set ns_sorted to sort(ns_valid, "requested_id")
        set ns_marked to []
        set ns_previous to nothing
        set ns_first to yes
        for each ns_row in ns_sorted
            set ns_duplicate to no
            if ns_first is no and ns_row.requested_id is ns_previous then
                set ns_duplicate to yes
            end
            set ns_marked to push(ns_marked, {index: ns_row.index, requested_id: ns_row.requested_id, needs_new: no, duplicate: ns_duplicate, task: ns_row.task})
            set ns_previous to ns_row.requested_id
            set ns_first to no
        end
        for each ns_row in ns_rows
            if ns_row.needs_new is yes then
                set ns_marked to push(ns_marked, {index: ns_row.index, requested_id: ns_row.requested_id, needs_new: yes, duplicate: no, task: ns_row.task})
            end
        end
        set ns_ordered to sort(ns_marked, "index")
        set ns_kept to []
        for each ns_row in ns_ordered
            if ns_row.needs_new is no and ns_row.duplicate is no then
                set ns_kept to push(ns_kept, ns_row.requested_id)
            end
        end
        set ns_kept to sort(ns_kept)
        set ns_candidate to ns_max + 1
        if ns_max >= MAX_TASK_ID then
            set ns_candidate to 1
        end
        set ns_tasks to []
        set ns_final_ids to []
        for each ns_row in ns_ordered
            set ns_id to ns_row.requested_id
            set ns_task to ns_row.task
            if ns_row.needs_new is yes or ns_row.duplicate is yes then
                set ns_candidate to first_free_id(ns_candidate, ns_kept)
                set ns_id to ns_candidate
                set ns_task to reidentified_task(ns_task, ns_id)
                set ns_candidate to next_id_candidate(ns_id)
            end
            set ns_tasks to push(ns_tasks, ns_task)
            set ns_final_ids to push(ns_final_ids, ns_id)
        end
        set ns_sorted_final to sort(ns_final_ids)
        set ns_final_max to 0
        for each ns_id in ns_final_ids
            if ns_id > ns_final_max then
                set ns_final_max to ns_id
            end
        end
        set ns_next_candidate to ns_final_max + 1
        if ns_final_max >= MAX_TASK_ID then
            set ns_next_candidate to 1
        end
        set ns_next_id to first_free_id(ns_next_candidate, ns_sorted_final)
        set ns_raw_next_id to valid_task_id(raw.next_id)
        if ns_raw_next_id is not nothing then
            if ns_raw_next_id >= ns_next_id and sorted_id_contains(ns_sorted_final, ns_raw_next_id) is no then
                set ns_next_id to ns_raw_next_id
            end
        end
        give back {version: STORE_VERSION, next_id: ns_next_id, tasks: ns_tasks}
    end
    to merge_stores(current, incoming)
        set ms_combined to chain(current.tasks, incoming.tasks)
        give back normalize_store({version: STORE_VERSION, next_id: current.next_id, tasks: ms_combined})
    end
    to validate_task_fields(item, strict_all)
        if not is_record(item) then
            give back {ok: no, message: "Cannot read task store: task entry must be an object"}
        end
        set vtf_keys to keys(item)
        for each vtf_key in vtf_keys
            if vtf_key is not "id" and vtf_key is not "title" and vtf_key is not "done" and vtf_key is not "tags" and vtf_key is not "created" and vtf_key is not "deadline" and vtf_key is not "completed" then
                give back {ok: no, message: "Cannot read task store: unknown task field '" + sanitize_display(to_text(vtf_key)) + "'"}
            end
        end
        if "id" is in vtf_keys then
            if valid_task_id(item.id) is nothing then
                give back {ok: no, message: "Cannot read task store: task id must be a whole number between 1 and " + to_text(MAX_TASK_ID)}
            end
        else if strict_all is yes then
            give back {ok: no, message: "Cannot read task store: task id is required"}
        end
        if "title" is in vtf_keys then
            if not is_text(item.title) then
                give back {ok: no, message: "Cannot read task store: task title must be text"}
            end
            if length(bytes.from_text(item.title)) > MAX_TITLE_BYTES then
                give back {ok: no, message: "Cannot read task store: task title is too long (max " + to_text(MAX_TITLE_BYTES) + " bytes)"}
            end
        else if strict_all is yes then
            give back {ok: no, message: "Cannot read task store: task title is required"}
        end
        if "done" is in vtf_keys then
            if item.done is not yes and item.done is not no then
                give back {ok: no, message: "Cannot read task store: task done field must be a boolean"}
            end
        else if strict_all is yes then
            give back {ok: no, message: "Cannot read task store: task done field is required"}
        end
        if "tags" is in vtf_keys then
            if not is_list(item.tags) then
                give back {ok: no, message: "Cannot read task store: task tags must be a list"}
            end
            set vtf_count to 0
            for each vtf_tag in item.tags
                set vtf_count to vtf_count + 1
                if vtf_count > MAX_TAGS_PER_TASK then
                    give back {ok: no, message: "Cannot read task store: too many tags on a task (max " + to_text(MAX_TAGS_PER_TASK) + ")"}
                end
                if not is_text(vtf_tag) then
                    give back {ok: no, message: "Cannot read task store: task tags must be text"}
                end
                if length(bytes.from_text(vtf_tag)) > MAX_TAG_BYTES then
                    give back {ok: no, message: "Cannot read task store: task tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes)"}
                end
                if text_byte_len(lowercase(trim(vtf_tag))) > MAX_TAG_BYTES then
                    give back {ok: no, message: "Cannot read task store: task tag is too long after normalization (max " + to_text(MAX_TAG_BYTES) + " bytes)"}
                end
            end
        else if strict_all is yes then
            give back {ok: no, message: "Cannot read task store: task tags are required"}
        end
        if "created" is in vtf_keys then
            if valid_timestamp(item.created) is nothing then
                give back {ok: no, message: "Cannot read task store: task created timestamp must be a whole number within range"}
            end
        else if strict_all is yes then
            give back {ok: no, message: "Cannot read task store: task created timestamp is required"}
        end
        if "deadline" is in vtf_keys then
            if item.deadline is not nothing then
                if valid_timestamp(item.deadline) is nothing then
                    give back {ok: no, message: "Cannot read task store: task deadline timestamp must be null or a whole number within range"}
                end
            end
        else if strict_all is yes then
            give back {ok: no, message: "Cannot read task store: task deadline field is required"}
        end
        if "completed" is in vtf_keys then
            if item.completed is not nothing then
                if valid_timestamp(item.completed) is nothing then
                    give back {ok: no, message: "Cannot read task store: task completed timestamp must be null or a whole number within range"}
                end
            end
        else if strict_all is yes then
            give back {ok: no, message: "Cannot read task store: task completed field is required"}
        end
        give back {ok: yes, message: ""}
    end
    to validate_raw_task_bounds(raw_tasks)
        if not is_list(raw_tasks) then
            give back {ok: no, message: "Cannot read task store: tasks must be a list"}
        end
        if length(raw_tasks) > MAX_TASKS then
            give back {ok: no, message: "Cannot read task store: too many tasks (max " + to_text(MAX_TASKS) + ")"}
        end
        set vtb_ids to []
        for each vtb_item in raw_tasks
            set vtb_fields to validate_task_fields(vtb_item, no)
            if vtb_fields.ok is no then
                give back vtb_fields
            end
            if is_record(vtb_item) and is_number(vtb_item.id) then
                set vtb_ids to push(vtb_ids, vtb_item.id)
            end
        end
        set vtb_sorted to sort(vtb_ids)
        set vtb_prev to nothing
        set vtb_first to yes
        for each vtb_id in vtb_sorted
            if vtb_first is no and vtb_id is vtb_prev then
                give back {ok: no, message: "Cannot read task store: duplicate task id " + to_text(vtb_id)}
            end
            set vtb_prev to vtb_id
            set vtb_first to no
        end
        give back {ok: yes, message: ""}
    end
    to validate_store_bounds(store)
        if not is_record(store) then
            give back {ok: no, message: "store must be an object"}
        end
        set vsb_keys to keys(store)
        for each vsb_key in vsb_keys
            if vsb_key is not "version" and vsb_key is not "next_id" and vsb_key is not "tasks" then
                give back {ok: no, message: "unknown store field '" + sanitize_display(to_text(vsb_key)) + "'"}
            end
        end
        if not ("version" is in vsb_keys) then
            give back {ok: no, message: "store version is required"}
        end
        if not is_number(store.version) then
            give back {ok: no, message: "store version must be the number " + to_text(STORE_VERSION)}
        end
        set vsb_version_ok to no
        try
            if floor(store.version) is store.version and store.version is STORE_VERSION then
                set vsb_version_ok to yes
            end
        catch error
            set vsb_version_ok to no
        end
        if vsb_version_ok is no then
            give back {ok: no, message: "store version must be the number " + to_text(STORE_VERSION)}
        end
        if not ("next_id" is in vsb_keys) then
            give back {ok: no, message: "next_id is required"}
        end
        if valid_task_id(store.next_id) is nothing then
            give back {ok: no, message: "next_id must be a whole number between 1 and " + to_text(MAX_TASK_ID)}
        end
        if not ("tasks" is in vsb_keys) then
            give back {ok: no, message: "tasks is required"}
        end
        if not is_list(store.tasks) then
            give back {ok: no, message: "tasks must be a list"}
        end
        if length(store.tasks) > MAX_TASKS then
            give back {ok: no, message: "too many tasks (max " + to_text(MAX_TASKS) + ")"}
        end
        set vsb_ids to []
        for each vsb_item in store.tasks
            set vsb_fields to validate_task_fields(vsb_item, yes)
            if vsb_fields.ok is no then
                set vsb_msg to vsb_fields.message
                if starts_with(vsb_msg, "Cannot read task store: ") then
                    set vsb_msg to text.slice(vsb_msg, 24, length(vsb_msg) - 24)
                end
                give back {ok: no, message: vsb_msg}
            end
            set vsb_ids to push(vsb_ids, vsb_item.id)
        end
        set vsb_sorted to sort(vsb_ids)
        set vsb_prev to nothing
        set vsb_first to yes
        for each vsb_id in vsb_sorted
            if vsb_first is no and vsb_id is vsb_prev then
                give back {ok: no, message: "duplicate task id " + to_text(vsb_id)}
            end
            set vsb_prev to vsb_id
            set vsb_first to no
        end
        give back {ok: yes, message: ""}
    end
    to load_store(path)
        if not is_text(path) or trim(path) is "" then
            give back {ok: no, kind: "io", store: empty_store(), message: "Cannot read task store: no path given"}
        end
        set ls_pre_meta to path_lstat_safe(path)
        if ls_pre_meta is not nothing then
            if is_text(ls_pre_meta.kind) and ls_pre_meta.kind is "directory" then
                give back {ok: no, kind: "io", store: empty_store(), message: "Cannot read task store: path is a directory"}
            end
            if metadata_is_regular(ls_pre_meta) is no then
                give back {ok: no, kind: "io", store: empty_store(), message: "Cannot read task store: path is not a regular file"}
            end
        end
        set ls_read to read_text_bounded(path, MAX_STORE_BYTES)
        if ls_read.ok is no then
            if ls_read.kind is "missing" then
                give back {ok: yes, kind: "", store: empty_store(), message: ""}
            end
            give back {ok: no, kind: "io", store: empty_store(), message: "Cannot read task store: " + sanitize_display(ls_read.message)}
        end
        set ls_text to ls_read.text
        set ls_bom to bytes.text([239, 187, 191])
        if starts_with(ls_text, ls_bom) then
            set ls_text to text.slice(ls_text, 1, length(ls_text) - 1)
        end
        if trim(ls_text) is "" then
            give back {ok: yes, kind: "", store: empty_store(), message: ""}
        end
        if json_within_budget(ls_text, MAX_JSON_DEPTH, MAX_JSON_NODES) is no then
            give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: JSON is too deeply nested or complex"}
        end
        set raw to nothing
        try
            set raw to json.parse(ls_text)
        catch error of Error problem
            give back {ok: no, kind: "parse", store: empty_store(), message: "Cannot read task store: " + sanitize_display(problem.message)}
        end
        if not is_record(raw) then
            give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: expected a JSON object"}
        end
        set ls_keys to keys(raw)
        if not ("version" is in ls_keys) and not ("tasks" is in ls_keys) then
            give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: expected a task store object with version or tasks"}
        end
        for each ls_key in ls_keys
            if ls_key is not "version" and ls_key is not "next_id" and ls_key is not "tasks" then
                give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: unknown store field '" + sanitize_display(to_text(ls_key)) + "'"}
            end
        end
        if "next_id" is in ls_keys then
            if valid_task_id(raw.next_id) is nothing then
                give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: next_id must be a whole number between 1 and " + to_text(MAX_TASK_ID)}
            end
        end
        if "version" is in ls_keys then
            set ls_version to raw.version
            if not is_number(ls_version) then
                give back {ok: no, kind: "version", store: empty_store(), message: "Cannot read task store: store version must be a number"}
            end
            if ls_version is not STORE_VERSION then
                give back {ok: no, kind: "version", store: empty_store(), message: "Cannot read task store: unsupported store version " + to_text(ls_version)}
            end
        end
        if "tasks" is in ls_keys then
            if not is_list(raw.tasks) then
                give back {ok: no, kind: "schema", store: empty_store(), message: "Cannot read task store: tasks must be a list"}
            end
            set ls_bounds to validate_raw_task_bounds(raw.tasks)
            if ls_bounds.ok is no then
                give back {ok: no, kind: "schema", store: empty_store(), message: ls_bounds.message}
            end
        end
        give back {ok: yes, kind: "", store: normalize_store(raw), message: ""}
    end
    to remove_file_quiet(target)
        if not is_text(target) or trim(target) is "" then
            give back nothing
        end
        anchored_delete_target(target)
        give back nothing
    end
    to proc_root_path(root)
        set prp_clean to "/proc"
        if is_text(root) then
            set prp_clean to trim(root)
            if prp_clean is "" then
                set prp_clean to "/proc"
            end
        end
        while length(prp_clean) > 1 and text.ends_with(prp_clean, "/")
            set prp_clean to text.slice(prp_clean, 0, length(prp_clean) - 1)
        end
        give back prp_clean
    end
    to proc_file(root, name)
        set pf_base to proc_root_path(root)
        if pf_base is "/" then
            give back "/" + name
        end
        give back pf_base + "/" + name
    end
    to current_pid()
        set cp_read to read_text_status(proc_file("/proc", "self/stat"))
        if cp_read.ok is yes then
            set cp_words to filter(text.split(cp_read.text, " "), is_not_empty)
            if length(cp_words) > 0 then
                set cp_pid to numeric_or(cp_words[0], 0)
                if cp_pid > 0 then
                    give back cp_pid
                end
            end
        end
        give back 0
    end
    to pid_alive(pid, root)
        set pa_number to numeric_or(pid, 0)
        if pa_number <= 0 then
            give back no
        end
        set pa_pid_text to to_text(math.floor(pa_number))
        if files.exists(proc_file(root, pa_pid_text)) is no then
            give back no
        end
        set pa_stat to read_text_status(proc_file(root, pa_pid_text + "/stat"))
        if pa_stat.ok is yes then
            set pa_parts to text.split(pa_stat.text, ")")
            if length(pa_parts) >= 2 then
                set pa_rest to pa_parts[length(pa_parts) - 1]
                set pa_words to filter(text.split(trim(pa_rest), " "), is_not_empty)
                if length(pa_words) > 0 then
                    set pa_state to pa_words[0]
                    if pa_state is "Z" or pa_state is "X" or pa_state is "x" then
                        give back no
                    end
                end
            end
        end
        give back yes
    end
    to process_start_time(pid, root)
        set pst_number to numeric_or(pid, 0)
        if pst_number <= 0 then
            give back ""
        end
        set pst_path to proc_file(root, to_text(math.floor(pst_number)) + "/stat")
        set pst_read to read_text_status(pst_path)
        if pst_read.ok is no then
            give back ""
        end
        set pst_parts to text.split(pst_read.text, ")")
        if length(pst_parts) < 2 then
            give back ""
        end
        set pst_rest to pst_parts[length(pst_parts) - 1]
        set pst_words to filter(text.split(trim(pst_rest), " "), is_not_empty)
        if length(pst_words) <= 19 then
            give back ""
        end
        set pst_value to pst_words[19]
        if regex.is_match(pst_value, "^[0-9]+$") is no then
            give back ""
        end
        give back pst_value
    end
    to sibling_parent_text(store_path)
        set spt_parent to "."
        if not is_text(store_path) or trim(store_path) is "" then
            give back spt_parent
        end
        try
            set spt_result to path.parent(store_path)
            if spt_result is not nothing then
                set spt_text to to_text(spt_result)
                if spt_text is not "" then
                    set spt_parent to spt_text
                end
            end
        catch error
            set spt_parent to "."
        end
        give back spt_parent
    end
    to default_lock_path(store_path)
        if not is_text(store_path) then
            give back ""
        end
        if trim(store_path) is "" then
            give back ""
        end
        set dlp_plain to store_path + LOCK_SUFFIX
        if text_byte_len(dlp_plain) + 128 <= MAX_NAME_BYTES then
            give back dlp_plain
        end
        set dlp_hash to text.slice(hash.sha256(store_path), 0, 32)
        give back join_path_text(sibling_parent_text(store_path), ".todo_cli_lock_" + dlp_hash + ".lock")
    end
    to default_backup_path(store_path)
        if not is_text(store_path) then
            give back ""
        end
        if trim(store_path) is "" then
            give back ""
        end
        set dbp_plain to store_path + BACKUP_SUFFIX
        if text_byte_len(dbp_plain) <= MAX_NAME_BYTES then
            give back dbp_plain
        end
        set dbp_hash to text.slice(hash.sha256(store_path), 0, 32)
        give back join_path_text(sibling_parent_text(store_path), ".todo_cli_bak_" + dbp_hash + ".bak")
    end
    to new_session(pid)
        set ns_now to time.now()
        give back to_text(pid) + "-" + to_text(ns_now.seconds) + "-" + to_text(ns_now.nanoseconds)
    end
    to lock_payload(pid, session)
        set lp_now to time.now().seconds
        set lp_payload to {pid: pid, session: session, epoch: lp_now, started_at: format_timestamp(lp_now, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION}
        set lp_start to process_start_time(pid, "/proc")
        if lp_start is not "" then
            set lp_payload.start_time to lp_start
        end
        give back lp_payload
    end
    to valid_lock_session(session)
        if not is_text(session) then
            give back no
        end
        if trim(session) is "" then
            give back no
        end
        if contains(session, "\n") or contains(session, "\r") or contains(session, "\t") then
            give back no
        end
        set vls_bytes to []
        try
            set vls_bytes to bytes.from_text(session)
        catch error
            give back no
        end
        if length(vls_bytes) > 512 then
            give back no
        end
        give back yes
    end
    to valid_lock_epoch(value)
        if not is_number(value) then
            give back no
        end
        if value < 1 then
            give back no
        end
        if value > MAX_TIMESTAMP then
            give back no
        end
        try
            if floor(value) is not value then
                give back no
            end
        catch error
            give back no
        end
        give back yes
    end
    to valid_lock_payload(owner)
        if not is_record(owner) then
            give back no
        end
        set vlp_keys to keys(owner)
        for each vlp_key in vlp_keys
            if vlp_key is not "pid" and vlp_key is not "session" and vlp_key is not "epoch" and vlp_key is not "started_at" and vlp_key is not "app" and vlp_key is not "version" and vlp_key is not "token" and vlp_key is not "start_time" then
                give back no
            end
        end
        if not ("pid" is in vlp_keys) or not ("session" is in vlp_keys) or not ("epoch" is in vlp_keys) then
            give back no
        end
        if not is_number(owner.pid) or owner.pid < 0 or owner.pid > MAX_TASK_ID then
            give back no
        end
        try
            if floor(owner.pid) is not owner.pid then
                give back no
            end
        catch error
            give back no
        end
        if valid_lock_session(owner.session) is no then
            give back no
        end
        if valid_lock_epoch(owner.epoch) is no then
            give back no
        end
        if "started_at" is in vlp_keys then
            if not is_text(owner.started_at) then
                give back no
            end
        end
        if "app" is in vlp_keys then
            if not is_text(owner.app) then
                give back no
            end
        end
        if "version" is in vlp_keys then
            if not is_text(owner.version) then
                give back no
            end
        end
        if "token" is in vlp_keys then
            if not is_text(owner.token) or owner.token is not owner.session then
                give back no
            end
        end
        if "start_time" is in vlp_keys then
            if not is_text(owner.start_time) then
                give back no
            end
            if trim(owner.start_time) is "" or length(owner.start_time) > 64 then
                give back no
            end
            if regex.is_match(owner.start_time, "^[0-9]+$") is no then
                give back no
            end
        end
        give back yes
    end
    to valid_pending_payload(marker)
        if not is_record(marker) then
            give back no
        end
        set vpp_keys to keys(marker)
        if not ("pid" is in vpp_keys) or not ("session" is in vpp_keys) or not ("epoch" is in vpp_keys) then
            give back no
        end
        for each vpp_key in vpp_keys
            if vpp_key is not "pid" and vpp_key is not "session" and vpp_key is not "epoch" then
                give back no
            end
        end
        if valid_task_id(marker.pid) is nothing then
            give back no
        end
        if valid_lock_session(marker.session) is no then
            give back no
        end
        if valid_lock_epoch(marker.epoch) is no then
            give back no
        end
        give back yes
    end
    to read_lock(path)
        set rl_read to read_text_bounded(path, MAX_LOCK_BYTES)
        if rl_read.ok is no then
            set rl_fail_kind to "io"
            if rl_read.kind is "missing" then
                set rl_fail_kind to "missing"
            else if rl_read.kind is "too_large" then
                set rl_fail_kind to "too_large"
            end
            give back {ok: no, owner: nothing, kind: rl_fail_kind, message: rl_read.message}
        end
        set rl_trimmed to trim(rl_read.text)
        if rl_trimmed is "" then
            give back {ok: no, owner: nothing, kind: "empty", message: "lock is empty"}
        end
        if json_within_budget(rl_trimmed, MAX_LOCK_JSON_DEPTH, MAX_LOCK_JSON_NODES) is no then
            set rl_budget_kind to "too_complex"
            if starts_with(rl_trimmed, "{") and not text.ends_with(rl_trimmed, "}") then
                set rl_budget_kind to "partial"
            end
            if starts_with(rl_trimmed, "[") and not text.ends_with(rl_trimmed, "]") then
                set rl_budget_kind to "partial"
            end
            give back {ok: no, owner: nothing, kind: rl_budget_kind, message: "lock JSON is too deeply nested or complex"}
        end
        set rl_owner to nothing
        try
            set rl_owner to json.parse(rl_trimmed)
        catch error
            set rl_kind to "invalid"
            if starts_with(rl_trimmed, "{") and not text.ends_with(rl_trimmed, "}") then
                set rl_kind to "partial"
            end
            if starts_with(rl_trimmed, "[") and not text.ends_with(rl_trimmed, "]") then
                set rl_kind to "partial"
            end
            give back {ok: no, owner: nothing, kind: rl_kind, message: "lock is not valid JSON"}
        end
        if not is_record(rl_owner) then
            give back {ok: no, owner: nothing, kind: "shape", message: "lock payload is not an object"}
        end
        if valid_lock_payload(rl_owner) is no then
            give back {ok: no, owner: nothing, kind: "schema", message: "lock payload is missing required fields or has invalid field values"}
        end
        give back {ok: yes, owner: rl_owner, kind: "", message: ""}
    end
    to lock_epoch_recent(value, now)
        if not valid_lock_epoch(value) then
            give back no
        end
        if value > now + 5 then
            give back no
        end
        if now - value <= LOCK_STALE_SECONDS then
            give back yes
        end
        give back no
    end
    to lock_owner_stale(owner, root)
        if not is_record(owner) then
            give back yes
        end
        if valid_lock_payload(owner) is no then
            give back yes
        end
        set los_pid to owner.pid
        if los_pid <= 0 then
            set los_now to time.now().seconds
            if owner.epoch > los_now + 5 then
                give back yes
            end
            if los_now - owner.epoch > LOCK_STALE_SECONDS then
                give back yes
            end
            give back no
        end
        if pid_alive(los_pid, root) is no then
            give back yes
        end
        // A live process is never considered stale solely because its epoch is
        // old or appears in the future (clock skew/NTP step). If the payload
        // carries a process start-time identity, a mismatch proves PID reuse;
        // otherwise fail closed and keep the live lock.
        set los_has_start to no
        set los_owner_start to ""
        try
            if is_text(owner.start_time) then
                set los_owner_start to owner.start_time
                set los_has_start to yes
            end
        catch error
            set los_has_start to no
        end
        if los_has_start is yes then
            set los_live_start to process_start_time(los_pid, root)
            if los_live_start is "" then
                give back no
            end
            if los_live_start is not los_owner_start then
                give back yes
            end
            give back no
        end
        give back no
    end
    to lock_owner_message(owner, path)
        set lom_pid to 0
        if is_record(owner) then
            set lom_pid to numeric_or(owner.pid, 0)
        end
        if lom_pid > 0 then
            give back "another todo_cli command is already using " + sanitize_display(path) + " (pid " + to_text(lom_pid) + ")"
        end
        give back "task store lock " + sanitize_display(path) + " is held by an unknown process"
    end
    to lock_stale(path, root)
        set ls_current to read_lock(path)
        if ls_current.ok is no then
            if ls_current.kind is "missing" or ls_current.kind is "io" or ls_current.kind is "too_large" then
                give back no
            end
            give back yes
        end
        give back lock_owner_stale(ls_current.owner, root)
    end
    to unique_temp_path(path, suffix)
        set utp_now to time.now()
        set utp_pid to current_pid()
        set utp_parent to sibling_parent_text(path)
        set utp_leaf to "store"
        try
            set utp_name_result to path.filename(path)
            if utp_name_result is not nothing then
                set utp_leaf to to_text(utp_name_result)
            end
        catch error
            set utp_leaf to "store"
        end
        set utp_stem to bounded_sibling_stem(utp_leaf, suffix + ".", SIBLING_TAIL_RESERVE)
        set utp_base_name to utp_stem + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds)
        set utp_candidate to join_path_text(utp_parent, utp_base_name)
        set utp_attempt to 0
        while files.exists(utp_candidate) and utp_attempt < 100
            set utp_attempt to utp_attempt + 1
            set utp_candidate to join_path_text(utp_parent, utp_base_name + "-" + to_text(utp_attempt))
        end
        if files.exists(utp_candidate) then
            give back nothing
        end
        give back utp_candidate
    end
    to create_exclusive_checked(target, content)
        if not is_text(target) or trim(target) is "" then
            give back no
        end
        set cec_info to path_preflight_target(target)
        if cec_info.ok is no then
            give back no
        end
        set cec_created to anchored_create_exclusive_named(cec_info, cec_info.name, content)
        if cec_created.ok is no then
            give back no
        end
        give back yes
    end
    to write_exclusive_temp_file(base_path, suffix, content)
        if not is_text(base_path) or trim(base_path) is "" then
            give back nothing
        end
        set wetf_info to path_preflight_target(base_path)
        if wetf_info.ok is no then
            give back nothing
        end
        set wetf_now to time.now()
        set wetf_stem to bounded_sibling_stem(wetf_info.name, suffix + ".", SIBLING_TAIL_RESERVE)
        set wetf_seed to wetf_stem + to_text(current_pid()) + "." + to_text(wetf_now.seconds) + "." + to_text(wetf_now.nanoseconds)
        set wetf_attempt to 0
        while wetf_attempt < 100
            set wetf_name to wetf_seed
            if wetf_attempt > 0 then
                set wetf_name to wetf_seed + "-" + to_text(wetf_attempt)
            end
            set wetf_result to anchored_create_exclusive_named(wetf_info, wetf_name, content)
            if wetf_result.ok is yes then
                give back to_text(wetf_result.canonical)
            end
            set wetf_attempt to wetf_attempt + 1
        end
        give back nothing
    end
    to backup_wanted(options)
        if options is nothing then
            give back yes
        end
        if options.no_backup is yes then
            give back no
        end
        if options.backup is no then
            give back no
        end
        give back yes
    end
    to normalize_path(value)
        if not is_text(value) then
            give back ""
        end
        set np_clean to trim(value)
        if np_clean is "" then
            give back ""
        end
        set np_result to resolve_real_quiet(np_clean)
        if np_result is "" then
            set np_result to np_clean
        end
        give back np_result
    end
    to paths_alias(left, right)
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if trim(left) is "" or trim(right) is "" then
            give back no
        end
        if normalize_path(left) is normalize_path(right) then
            give back yes
        end
        try
            if path.same_file(left, right) is yes then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end
    to path_under_protocol_prefix(target, base)
        if not is_text(target) or not is_text(base) then
            give back no
        end
        set pup_target to normalize_path(target)
        set pup_base to normalize_path(base)
        if pup_target is "" or pup_base is "" then
            give back no
        end
        if pup_target is pup_base then
            give back yes
        end
        if starts_with(pup_target, pup_base + ".") then
            give back yes
        end
        if starts_with(pup_target, pup_base + "~") then
            give back yes
        end
        give back no
    end
    to protocol_path_kind(target, store_path)
        if not is_text(target) or not is_text(store_path) then
            give back ""
        end
        if trim(target) is "" or trim(store_path) is "" then
            give back ""
        end
        if paths_alias(target, store_path) then
            give back "store"
        end
        set ppk_lock to default_lock_path(store_path)
        if paths_alias(target, ppk_lock) or path_under_protocol_prefix(target, ppk_lock) then
            give back "lock"
        end
        set ppk_backup to default_backup_path(store_path)
        if paths_alias(target, ppk_backup) or path_under_protocol_prefix(target, ppk_backup) then
            give back "backup"
        end
        set ppk_target_norm to normalize_path(target)
        set ppk_store_norm to normalize_path(store_path)
        if starts_with(ppk_target_norm, ppk_store_norm + ".tmp.") or starts_with(ppk_target_norm, ppk_store_norm + ".corrupt.") then
            give back "temp"
        end
        if starts_with(ppk_target_norm, ppk_store_norm + ".lock.") then
            give back "lock"
        end
        give back ""
    end
    to protocol_path_error(target, store_path, role)
        set ppe_kind to protocol_path_kind(target, store_path)
        if ppe_kind is "" then
            give back ""
        end
        if ppe_kind is "store" then
            give back "The " + role + " path must not be the store path."
        end
        if ppe_kind is "lock" then
            give back "The " + role + " path must not be the store lock path or a lock protocol file."
        end
        if ppe_kind is "backup" then
            give back "The " + role + " path must not be the store backup path or a backup temporary file."
        end
        give back "The " + role + " path must not be a store temporary or quarantine file."
    end
    to export_path_error(target, store_path)
        give back protocol_path_error(target, store_path, "export")
    end
    to backup_target_path_error(target, store_path)
        set btpe_kind to protocol_path_kind(target, store_path)
        if btpe_kind is "" then
            give back ""
        end
        if btpe_kind is "store" then
            give back "The backup path must not be the store path."
        end
        if btpe_kind is "lock" then
            give back "The backup path must not be the store lock path or a lock protocol file."
        end
        if btpe_kind is "backup" then
            if paths_alias(target, default_backup_path(store_path)) then
                give back ""
            end
            give back "The backup path must not be the store backup path or a backup temporary file."
        end
        give back "The backup path must not be a store temporary or quarantine file."
    end
    to restore_source_path_error(target, store_path)
        set rspe_kind to protocol_path_kind(target, store_path)
        if rspe_kind is "store" then
            give back "The restore source must not be the store path."
        end
        if rspe_kind is "lock" then
            give back "The restore source must not be the store lock path or a lock protocol file."
        end
        if rspe_kind is "backup" then
            if paths_alias(target, default_backup_path(store_path)) then
                give back ""
            end
            give back "The restore source must not be a backup temporary file."
        end
        if rspe_kind is "temp" then
            give back "The restore source must not be a store temporary or quarantine file."
        end
        give back ""
    end
    to save_store_with_options(path, store, options)
        if not is_text(path) then
            give back {ok: no, message: "no store path given", backup: "", rotated: no}
        end
        if trim(path) is "" then
            give back {ok: no, message: "no store path given", backup: "", rotated: no}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": path is not a regular file", backup: "", rotated: no}
        end
        set sso_info to path_preflight_target(path)
        if sso_info.ok is no then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": path is not a regular file (" + sanitize_display(sso_info.message) + ")", backup: "", rotated: no}
        end
        set sso_leaf to path_leaf_regular_status(sso_info)
        if sso_leaf.ok is no or (sso_leaf.exists is yes and sso_leaf.regular is no) then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": path is not a regular file", backup: "", rotated: no}
        end
        set sso_bounds to validate_store_bounds(store)
        if sso_bounds.ok is no then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": " + sso_bounds.message, backup: "", rotated: no}
        end
        set sso_payload to safe_json(store)
        if length(bytes.from_text(sso_payload)) > MAX_STORE_BYTES then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": store exceeds max " + to_text(MAX_STORE_BYTES) + " bytes", backup: "", rotated: no}
        end
        set sso_backup to default_backup_path(path)
        set sso_rotated to no
        if backup_wanted(options) is yes and sso_leaf.exists is yes then
            set sso_old_read to anchored_read_regular(path, MAX_STORE_BYTES)
            if sso_old_read.ok is yes then
                set sso_old_text to sso_old_read.text
                set sso_bom to bytes.text([239, 187, 191])
                if starts_with(sso_old_text, sso_bom) then
                    set sso_old_text to text.slice(sso_old_text, 1, length(sso_old_text) - 1)
                end
                if trim(sso_old_text) is not "" then
                    set sso_existing to load_store(path)
                    if sso_existing.ok is yes then
                        set sso_backup_info to path_preflight_target(sso_backup)
                        if sso_backup_info.ok is no then
                            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": backup path is not a regular file", backup: "", rotated: no}
                        end
                        set sso_backup_leaf to path_leaf_regular_status(sso_backup_info)
                        if sso_backup_leaf.ok is no or (sso_backup_leaf.exists is yes and sso_backup_leaf.regular is no) then
                            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": backup path is not a regular file", backup: "", rotated: no}
                        end
                        set sso_backup_write to atomic_write_file(sso_backup, sso_old_read.text)
                        if sso_backup_write.ok is no then
                            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": cannot write backup: " + sanitize_display(sso_backup_write.message), backup: "", rotated: no}
                        end
                        set sso_rotated to yes
                    end
                end
            end
        end
        set sso_written to atomic_write_file(path, sso_payload)
        if sso_written.ok is no then
            give back {ok: no, message: "cannot write task store " + sanitize_display(path) + ": " + sanitize_display(sso_written.message), backup: "", rotated: no}
        end
        give back {ok: yes, message: "", backup: sso_backup, rotated: sso_rotated}
    end
    to save_store(path, store)
        give back save_store_with_options(path, store, {})
    end
    to quarantine_store_result(path)
        if not is_text(path) or trim(path) is "" then
            give back {ok: no, path: "", content: ""}
        end
        set qso_read to anchored_read_regular(path, MAX_STORE_BYTES)
        if qso_read.ok is no then
            give back {ok: no, path: "", content: ""}
        end
        set qso_info to path_preflight_target(path)
        if qso_info.ok is no then
            give back {ok: no, path: "", content: ""}
        end
        set qso_now to time.now()
        set qso_stem to bounded_sibling_stem(qso_info.name, ".corrupt.", SIBLING_TAIL_RESERVE)
        set qso_base to qso_stem + to_text(qso_now.seconds) + "-" + to_text(qso_now.nanoseconds)
        set qso_attempt to 0
        while qso_attempt < 100
            set qso_name to qso_base
            if qso_attempt > 0 then
                set qso_name to qso_base + "-" + to_text(qso_attempt)
            end
            set qso_created to anchored_create_exclusive_named(qso_info, qso_name, qso_read.text)
            if qso_created.ok is yes then
                give back {ok: yes, path: join_path_text(qso_info.parent, qso_name), content: qso_read.text}
            end
            set qso_attempt to qso_attempt + 1
        end
        give back {ok: no, path: "", content: ""}
    end
    to quarantine_store(path)
        set qs_result to quarantine_store_result(path)
        give back qs_result.path
    end
    to load_or_recover_store(lor_path)
        set lor_loaded to load_store(lor_path)
        if lor_loaded.ok is yes then
            give back {ok: yes, store: lor_loaded.store, recovered: no, fresh: no, backup: "", message: ""}
        end
        if lor_loaded.kind is "version" then
            give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: "", message: lor_loaded.message + " (left untouched; restore from a valid backup explicitly)"}
        end
        if lor_loaded.kind is "parse" or lor_loaded.kind is "schema" then
            set lor_quarantine to quarantine_store_result(lor_path)
            if lor_quarantine.ok is yes then
                set lor_backup to lor_quarantine.path
                set lor_recheck to anchored_read_regular(lor_path, MAX_STORE_BYTES)
                if lor_recheck.ok is no or lor_recheck.text is not lor_quarantine.content then
                    give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: lor_backup, message: lor_loaded.message + " (left untouched because the corrupt store changed during quarantine; copy saved to " + sanitize_display(lor_backup) + ")"}
                end
                set lor_deleted to anchored_delete_target(lor_path)
                if lor_deleted.ok is no or path_lstat_safe(lor_path) is not nothing then
                    give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: lor_backup, message: lor_loaded.message + " (quarantine copy saved to " + sanitize_display(lor_backup) + " but the corrupt store could not be removed safely)"}
                end
                give back {ok: yes, store: empty_store(), recovered: yes, fresh: yes, backup: lor_backup, message: "Recovered from a corrupt task store; the unreadable copy was saved to " + sanitize_display(lor_backup) + "."}
            end
            give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: "", message: lor_loaded.message + " (left untouched because the unreadable store could not be quarantined safely)"}
        end
        give back {ok: no, store: empty_store(), recovered: no, fresh: no, backup: "", message: lor_loaded.message + " (left untouched because the store could not be read safely)"}
    end
    to task_index(store, id)
        set index to 0
        for each task in store.tasks
            if task.id is id then
                give back index
            end
            set index to index + 1
        end
        give back -1
    end
    to find_task(store, id)
        set index to task_index(store, id)
        if index < 0 then
            give back nothing
        end
        give back store.tasks[index]
    end
    to replace_task(store, id, replacement)
        set index to task_index(store, id)
        if index < 0 then
            give back store
        end
        set tasks to []
        set position to 0
        for each task in store.tasks
            if position is index then
                set tasks to push(tasks, replacement)
            else
                set tasks to push(tasks, task)
            end
            set position to position + 1
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to mutation_store_usable(store)
        if not is_record(store) then
            give back no
        end
        if not is_list(store.tasks) then
            give back no
        end
        give back yes
    end
    to mutation_title_valid(title)
        if not is_text(title) then
            give back no
        end
        if text_byte_len(title) > MAX_TITLE_BYTES then
            give back no
        end
        give back yes
    end
    to add_task(store, title, tags, deadline, created)
        if mutation_store_usable(store) is no then
            give back store
        end
        if length(store.tasks) >= MAX_TASKS then
            give back store
        end
        if not is_text(title) then
            give back store
        end
        set clean_title to trim(title)
        if clean_title is "" then
            set clean_title to "(untitled)"
        end
        if mutation_title_valid(clean_title) is no then
            give back store
        end
        set at_checked to normalize_tags_checked(tags)
        if at_checked.ok is no or length(at_checked.tags) > MAX_TAGS_PER_TASK then
            give back store
        end
        set at_deadline to deadline
        if at_deadline is not nothing then
            if valid_timestamp(at_deadline) is nothing then
                give back store
            end
        end
        set at_created to valid_timestamp(created)
        if at_created is nothing then
            give back store
        end
        set at_seen to []
        for each at_existing in store.tasks
            set at_seen to push(at_seen, at_existing.id)
        end
        set at_candidate to store.next_id
        if not is_number(at_candidate) then
            set at_candidate to 1
        end
        set at_id to free_task_id(at_candidate, at_seen)
        set task to {id: at_id, title: clean_title, done: no, tags: at_checked.tags, created: at_created, deadline: at_deadline, completed: nothing}
        give back {version: store.version, next_id: free_task_id(next_id_candidate(at_id), chain(at_seen, [at_id])), tasks: push(store.tasks, task)}
    end
    to duplicate_task(store, id, now)
        if mutation_store_usable(store) is no then
            give back store
        end
        set dt_source to find_task(store, id)
        if dt_source is nothing then
            give back store
        end
        set dt_created to now
        set dt_updated to add_task(store, dt_source.title, dt_source.tags, dt_source.deadline, dt_created)
        give back dt_updated
    end
    to complete_task(store, id, now)
        if mutation_store_usable(store) is no then
            give back store
        end
        if valid_timestamp(now) is nothing then
            give back store
        end
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        if task.done is yes then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: yes, tags: task.tags, created: task.created, deadline: task.deadline, completed: now}
        give back replace_task(store, id, updated)
    end
    to reopen_task(store, id)
        if mutation_store_usable(store) is no then
            give back store
        end
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: no, tags: task.tags, created: task.created, deadline: task.deadline, completed: nothing}
        give back replace_task(store, id, updated)
    end
    to rename_task(store, id, title)
        if mutation_store_usable(store) is no then
            give back store
        end
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        if not is_text(title) then
            give back store
        end
        set clean_title to trim(title)
        if clean_title is "" then
            give back store
        end
        if mutation_title_valid(clean_title) is no then
            give back store
        end
        set updated to {id: task.id, title: clean_title, done: task.done, tags: task.tags, created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to add_task_tags(store, id, tags)
        if mutation_store_usable(store) is no then
            give back store
        end
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        if not is_list(tags) then
            give back store
        end
        set att_checked to normalize_tags_checked(chain(task.tags, tags))
        if att_checked.ok is no or length(att_checked.tags) > MAX_TAGS_PER_TASK then
            give back store
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: att_checked.tags, created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to remove_task_tag(store, id, tag)
        if mutation_store_usable(store) is no then
            give back store
        end
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        set clean to lowercase(trim(tag))
        set kept to []
        for each existing in task.tags
            if existing is not clean then
                set kept to push(kept, existing)
            end
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: kept, created: task.created, deadline: task.deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to rename_tag(store, old_tag, new_tag)
        if mutation_store_usable(store) is no then
            give back store
        end
        if not is_text(old_tag) or not is_text(new_tag) then
            give back store
        end
        if text_byte_len(old_tag) > MAX_TAG_BYTES or text_byte_len(new_tag) > MAX_TAG_BYTES then
            give back store
        end
        set rt_old to lowercase(trim(old_tag))
        set rt_new to lowercase(trim(new_tag))
        if rt_old is "" or rt_new is "" then
            give back store
        end
        if text_byte_len(rt_old) > MAX_TAG_BYTES or text_byte_len(rt_new) > MAX_TAG_BYTES then
            give back store
        end
        set rt_tasks to []
        for each rt_task in store.tasks
            set rt_tags to []
            for each rt_tag in rt_task.tags
                if rt_tag is rt_old then
                    if not (rt_new is in rt_tags) then
                        set rt_tags to push(rt_tags, rt_new)
                    end
                else
                    if not (rt_tag is in rt_tags) then
                        set rt_tags to push(rt_tags, rt_tag)
                    end
                end
            end
            if length(rt_tags) > MAX_TAGS_PER_TASK then
                give back store
            end
            set rt_checked to normalize_tags_checked(rt_tags)
            if rt_checked.ok is no or length(rt_checked.tags) > MAX_TAGS_PER_TASK then
                give back store
            end
            set rt_updated to {id: rt_task.id, title: rt_task.title, done: rt_task.done, tags: rt_checked.tags, created: rt_task.created, deadline: rt_task.deadline, completed: rt_task.completed}
            set rt_tasks to push(rt_tasks, rt_updated)
        end
        give back {version: store.version, next_id: store.next_id, tasks: rt_tasks}
    end
    to set_task_deadline(store, id, deadline)
        if mutation_store_usable(store) is no then
            give back store
        end
        set task to find_task(store, id)
        if task is nothing then
            give back store
        end
        if deadline is not nothing then
            if valid_timestamp(deadline) is nothing then
                give back store
            end
        end
        set updated to {id: task.id, title: task.title, done: task.done, tags: task.tags, created: task.created, deadline: deadline, completed: task.completed}
        give back replace_task(store, id, updated)
    end
    to remove_task(store, id)
        if task_index(store, id) < 0 then
            give back store
        end
        set tasks to []
        for each task in store.tasks
            if task.id is not id then
                set tasks to push(tasks, task)
            end
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to clear_completed(store)
        set tasks to []
        for each task in store.tasks
            if task.done is no then
                set tasks to push(tasks, task)
            end
        end
        give back {version: store.version, next_id: store.next_id, tasks: tasks}
    end
    to all_tags(store)
        set at_all to []
        for each at_task in store.tasks
            for each at_tag in at_task.tags
                set at_all to push(at_all, at_tag)
            end
        end
        set at_sorted to sort(at_all)
        set at_unique to []
        set at_previous to nothing
        set at_first to yes
        for each at_tag in at_sorted
            if at_first is yes or at_tag is not at_previous then
                set at_unique to push(at_unique, at_tag)
            end
            set at_previous to at_tag
            set at_first to no
        end
        give back at_unique
    end
    to is_leap_year(year)
        if year mod 4 is not 0 then
            give back no
        end
        if year mod 100 is not 0 then
            give back yes
        end
        if year mod 400 is 0 then
            give back yes
        end
        give back no
    end
    to days_in_utc_month(year, month)
        if month is 2 then
            if is_leap_year(year) is yes then
                give back 29
            end
            give back 28
        end
        if month is 4 or month is 6 or month is 9 or month is 11 then
            give back 30
        end
        give back 31
    end
    to days_from_civil(year, month, day)
        set dfc_y to year
        if month <= 2 then
            set dfc_y to dfc_y - 1
        end
        set dfc_era to math.floor(dfc_y / 400)
        set dfc_yoe to dfc_y - dfc_era * 400
        set dfc_mp to month - 3
        if month <= 2 then
            set dfc_mp to month + 9
        end
        set dfc_doy to math.floor((153 * dfc_mp + 2) / 5) + day - 1
        set dfc_doe to dfc_yoe * 365 + math.floor(dfc_yoe / 4) - math.floor(dfc_yoe / 100) + dfc_doy
        give back dfc_era * 146097 + dfc_doe - 719468
    end
    to civil_from_days(day_number)
        set cfd_z to day_number + 719468
        set cfd_era to math.floor(cfd_z / 146097)
        set cfd_doe to cfd_z - cfd_era * 146097
        set cfd_yoe to math.floor((cfd_doe - math.floor(cfd_doe / 1460) + math.floor(cfd_doe / 36524) - math.floor(cfd_doe / 146096)) / 365)
        set cfd_y to cfd_yoe + cfd_era * 400
        set cfd_doy to cfd_doe - (365 * cfd_yoe + math.floor(cfd_yoe / 4) - math.floor(cfd_yoe / 100))
        set cfd_mp to math.floor((5 * cfd_doy + 2) / 153)
        set cfd_d to cfd_doy - math.floor((153 * cfd_mp + 2) / 5) + 1
        set cfd_m to cfd_mp - 9
        if cfd_mp < 10 then
            set cfd_m to cfd_mp + 3
        end
        if cfd_m <= 2 then
            set cfd_y to cfd_y + 1
        end
        give back {year: cfd_y, month: cfd_m, day: cfd_d}
    end
    to format_utc_parts(value)
        set fup_days to math.floor(value / DAY_SECONDS)
        set fup_sod to value - fup_days * DAY_SECONDS
        if fup_sod < 0 then
            set fup_sod to fup_sod + DAY_SECONDS
            set fup_days to fup_days - 1
        end
        set fup_civil to civil_from_days(fup_days)
        set fup_hour to math.floor(fup_sod / 3600)
        set fup_minute to math.floor((fup_sod - fup_hour * 3600) / 60)
        set fup_second to fup_sod - fup_hour * 3600 - fup_minute * 60
        give back {year: fup_civil.year, month: fup_civil.month, day: fup_civil.day, hour: fup_hour, minute: fup_minute, second: fup_second}
    end
    to is_overdue(task, now)
        if task.done is yes then
            give back no
        end
        if task.deadline is nothing then
            give back no
        end
        give back math.floor(task.deadline / DAY_SECONDS) < math.floor(now / DAY_SECONDS)
    end
    to is_due_soon(task, now)
        if task.done is yes then
            give back no
        end
        if task.deadline is nothing then
            give back no
        end
        if is_overdue(task, now) is yes then
            give back no
        end
        set ids_deadline_day to math.floor(task.deadline / DAY_SECONDS)
        set ids_now_day to math.floor(now / DAY_SECONDS)
        give back ids_deadline_day <= ids_now_day + 1
    end
    to matches_status(task, status)
        if status is "all" then
            give back yes
        end
        if status is "done" then
            give back task.done is yes
        end
        give back task.done is no
    end
    to matches_tag(task, tag)
        if tag is nothing then
            give back yes
        end
        if not is_text(tag) then
            give back no
        end
        set mt_want to lowercase(trim(tag))
        if mt_want is "" then
            give back no
        end
        if not is_list(task.tags) then
            give back no
        end
        for each mt_tag in task.tags
            if is_text(mt_tag) then
                if lowercase(trim(mt_tag)) is mt_want then
                    give back yes
                end
            end
        end
        give back no
    end
    to matches_due(task, overdue, due_before, now)
        if overdue is yes then
            if is_overdue(task, now) is no then
                give back no
            end
        end
        if due_before is not nothing then
            if task.deadline is nothing then
                give back no
            end
            if task.deadline >= due_before then
                give back no
            end
        end
        give back yes
    end
    to query_tasks(store, status, tag, overdue, due_before, now)
        set clean_tag to nothing
        if is_text(tag) then
            set clean to lowercase(trim(tag))
            if clean is not "" then
                set clean_tag to clean
            end
        end
        set found to []
        for each task in store.tasks
            if matches_status(task, status) is yes then
                if matches_tag(task, clean_tag) is yes then
                    if matches_due(task, overdue, due_before, now) is yes then
                        set found to push(found, task)
                    end
                end
            end
        end
        give back found
    end
    to matches_search(task, query)
        if query is nothing then
            give back yes
        end
        set ms_needle to lowercase(trim(query))
        if ms_needle is "" then
            give back yes
        end
        if contains(lowercase(task.title), ms_needle) is yes then
            give back yes
        end
        if is_list(task.tags) then
            for each ms_tag in task.tags
                if is_text(ms_tag) then
                    if contains(lowercase(ms_tag), ms_needle) is yes then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to search_tasks(tasks, query)
        set st_found to []
        for each st_task in tasks
            if matches_search(st_task, query) is yes then
                set st_found to push(st_found, st_task)
            end
        end
        give back st_found
    end
    to compare_text_values(left, right)
        set ctv_left to lowercase(to_text(left))
        set ctv_right to lowercase(to_text(right))
        if ctv_left is ctv_right then
            give back 0
        end
        set ctv_ordered to sort([ctv_left, ctv_right])
        if ctv_ordered[0] is ctv_left then
            give back -1
        end
        give back 1
    end
    to compare_numeric_values(left, right)
        if left < right then
            give back -1
        end
        if left > right then
            give back 1
        end
        give back 0
    end
    to compare_tasks(left, right, field)
        if field is "id" then
            give back compare_numeric_values(left.id, right.id)
        end
        if field is "created" then
            give back compare_numeric_values(left.created, right.created)
        end
        if field is "due" then
            if left.deadline is nothing and right.deadline is nothing then
                give back 0
            end
            if left.deadline is nothing then
                give back 1
            end
            if right.deadline is nothing then
                give back -1
            end
            give back compare_numeric_values(left.deadline, right.deadline)
        end
        if field is "status" then
            set ct_left_done to 0
            if left.done is yes then
                set ct_left_done to 1
            end
            set ct_right_done to 0
            if right.done is yes then
                set ct_right_done to 1
            end
            give back compare_numeric_values(ct_left_done, ct_right_done)
        end
        give back compare_text_values(left.title, right.title)
    end
    to insert_sorted(ordered, task, field, descending)
        set ins_result to []
        set ins_placed to no
        for each existing in ordered
            if ins_placed is no then
                set ins_comparison to compare_tasks(task, existing, field)
                if descending is yes then
                    set ins_comparison to -ins_comparison
                end
                if ins_comparison < 0 then
                    set ins_result to push(ins_result, task)
                    set ins_placed to yes
                end
            end
            set ins_result to push(ins_result, existing)
        end
        if ins_placed is no then
            set ins_result to push(ins_result, task)
        end
        give back ins_result
    end
    to task_sort_key(task, field)
        if field is "id" then
            give back task.id
        end
        if field is "created" then
            give back task.created
        end
        if field is "due" then
            if task.deadline is nothing then
                give back MAX_TIMESTAMP + 1
            end
            give back task.deadline
        end
        if field is "status" then
            if task.done is yes then
                give back 1
            end
            give back 0
        end
        give back lowercase(task.title)
    end
    to zero_pad(value, width)
        set zp_text to to_text(value)
        while length(zp_text) < width
            set zp_text to "0" + zp_text
        end
        give back zp_text
    end
    to timestamp_sort_text(value)
        if value is nothing then
            give back zero_pad(MAX_TIMESTAMP - MIN_TIMESTAMP + 1, 16)
        end
        give back zero_pad(math.floor(value - MIN_TIMESTAMP), 16)
    end
    to task_sort_text(task, field, index)
        set tst_tie to bytes.text([0]) + zero_pad(index, 16)
        if field is "id" then
            give back zero_pad(task.id, 16) + tst_tie
        end
        if field is "created" then
            give back zero_pad(math.floor(task.created - MIN_TIMESTAMP), 16) + tst_tie
        end
        if field is "due" then
            give back timestamp_sort_text(task.deadline) + tst_tie
        end
        if field is "status" then
            if task.done is yes then
                give back "1" + tst_tie
            end
            give back "0" + tst_tie
        end
        give back lowercase(task.title) + tst_tie
    end
    to sort_tasks(tasks, field, descending)
        if not is_list(tasks) then
            give back []
        end
        set st_wrapped to []
        set st_index to 0
        for each st_each in tasks
            set st_wrapped to push(st_wrapped, {task: st_each, key: task_sort_text(st_each, field, st_index)})
            set st_index to st_index + 1
        end
        set st_sorted to sort(st_wrapped, "key")
        if descending is yes then
            set st_sorted to reverse(st_sorted)
        end
        set st_ordered to []
        for each st_item in st_sorted
            set st_ordered to push(st_ordered, st_item.task)
        end
        give back st_ordered
    end
    to apply_task_limit(tasks, limit)
        if limit is nothing then
            give back tasks
        end
        set atl_limited to []
        set atl_index to 0
        while atl_index < length(tasks) and atl_index < limit
            set atl_limited to push(atl_limited, tasks[atl_index])
            set atl_index to atl_index + 1
        end
        give back atl_limited
    end
    to select_tasks(store, parsed, now)
        set sel_tasks to query_tasks(store, parsed.status, parsed.tag, parsed.overdue, parsed.due_before, now)
        set sel_tasks to search_tasks(sel_tasks, parsed.search)
        if parsed.sort_field is not "none" then
            set sel_tasks to sort_tasks(sel_tasks, parsed.sort_field, parsed.descending)
        end
        give back apply_task_limit(sel_tasks, parsed.limit)
    end
    to format_timestamp(value, pattern)
        if not is_number(value) then
            give back ""
        end
        if value < MIN_TIMESTAMP or value > MAX_TIMESTAMP then
            give back ""
        end
        set ftp_int to math.floor(value)
        set ftp_parts to format_utc_parts(ftp_int)
        set ftp_y to zero_pad(ftp_parts.year, 4)
        set ftp_m to zero_pad(ftp_parts.month, 2)
        set ftp_d to zero_pad(ftp_parts.day, 2)
        set ftp_h to zero_pad(ftp_parts.hour, 2)
        set ftp_min to zero_pad(ftp_parts.minute, 2)
        set ftp_s to zero_pad(ftp_parts.second, 2)
        if pattern is "%Y-%m-%d" then
            give back ftp_y + "-" + ftp_m + "-" + ftp_d
        end
        if pattern is "%Y-%m-%d %H:%M:%S" then
            give back ftp_y + "-" + ftp_m + "-" + ftp_d + " " + ftp_h + ":" + ftp_min + ":" + ftp_s
        end
        if pattern is "%H:%M:%S" then
            give back ftp_h + ":" + ftp_min + ":" + ftp_s
        end
        if pattern is "%Y" then
            give back ftp_y
        end
        if pattern is "%m" then
            give back ftp_m
        end
        if pattern is "%d" then
            give back ftp_d
        end
        give back ""
    end
    to format_task(task, now)
        set marker to "[ ]"
        if task.done is yes then
            set marker to "[x]"
        end
        set line to marker + " #" + to_text(task.id) + " " + sanitize_display(task.title)
        if length(task.tags) > 0 then
            set ft_display_tags to []
            for each ft_tag in task.tags
                set ft_display_tags to push(ft_display_tags, sanitize_display(ft_tag))
            end
            set line to line + "  tags: " + join(ft_display_tags, ",")
        end
        if task.deadline is not nothing then
            set ft_due_text to format_timestamp(task.deadline, "%Y-%m-%d")
            if ft_due_text is not "" then
                set line to line + "  due: " + ft_due_text
                if task.done is no then
                    if is_overdue(task, now) is yes then
                        set line to line + " (overdue)"
                    else if is_due_soon(task, now) is yes then
                        set line to line + " (due soon)"
                    end
                end
            end
        end
        if task.done is yes then
            if task.completed is not nothing then
                set ft_done_text to format_timestamp(task.completed, "%Y-%m-%d")
                if ft_done_text is not "" then
                    set line to line + "  done: " + ft_done_text
                end
            end
        end
        give back line
    end
    to format_tasks(tasks, now)
        if length(tasks) is 0 then
            give back "No tasks."
        end
        set lines to []
        for each task in tasks
            set lines to push(lines, format_task(task, now))
        end
        give back join(lines, "\n")
    end
    to format_stats(store, now)
        set total to length(store.tasks)
        set pending to length(query_tasks(store, "pending", nothing, no, nothing, now))
        set done to length(query_tasks(store, "done", nothing, no, nothing, now))
        set overdue to length(query_tasks(store, "pending", nothing, yes, nothing, now))
        set tags to all_tags(store)
        give back "Total: " + to_text(total) + "\nPending: " + to_text(pending) + "\nDone: " + to_text(done) + "\nOverdue: " + to_text(overdue) + "\nTags: " + to_text(length(tags))
    end
    to parse_number(text)
        try
            set value to to_number(text)
            give back {ok: yes, value: value, message: ""}
        catch error
            give back {ok: no, value: 0, message: "Not a number: " + sanitize_display(text)}
        end
    end
    to parse_positive_id(text)
        set ppi_clean to trim(text)
        if regex.is_match(ppi_clean, "^[0-9]+$") is no then
            set ppi_parsed to parse_number(ppi_clean)
            if ppi_parsed.ok is no then
                give back {ok: no, value: 0, message: "Task id must be a number."}
            end
            give back {ok: no, value: 0, message: "Task id must be a whole number."}
        end
        set parsed to parse_number(ppi_clean)
        if parsed.ok is no then
            give back {ok: no, value: 0, message: "Task id must be a number."}
        end
        set value to parsed.value
        if value < 1 then
            give back {ok: no, value: 0, message: "Task id must be positive."}
        end
        if value > MAX_TASK_ID then
            give back {ok: no, value: 0, message: "Task id is too large."}
        end
        give back {ok: yes, value: value, message: ""}
    end
    to is_digits_only(value, min_len, max_len)
        if not is_text(value) then
            give back no
        end
        set ido_len to length(value)
        if ido_len < min_len or ido_len > max_len then
            give back no
        end
        if regex.is_match(value, "^[0-9]+$") is no then
            give back no
        end
        give back yes
    end
    to is_date_shape(value)
        if not is_text(value) then
            give back no
        end
        set ids_parts to text.split(value, "-")
        if length(ids_parts) is not 3 then
            give back no
        end
        if is_digits_only(ids_parts[0], 4, 9) is no then
            give back no
        end
        if is_digits_only(ids_parts[1], 2, 2) is no then
            give back no
        end
        if is_digits_only(ids_parts[2], 2, 2) is no then
            give back no
        end
        give back yes
    end
    to parse_deadline(text)
        if not is_text(text) then
            give back {ok: no, value: nothing, message: "Cannot read deadline '': use YYYY-MM-DD."}
        end
        set clean to trim(text)
        if clean is "" or lowercase(clean) is "none" then
            give back {ok: yes, value: nothing, message: ""}
        end
        set pd_date_part to ""
        set pd_time_part to ""
        set pd_date_only to no
        if is_date_shape(clean) is yes then
            set pd_date_part to clean
            set pd_date_only to yes
        else
            set pd_trimmed_tz to clean
            if text.ends_with(pd_trimmed_tz, "Z") then
                set pd_trimmed_tz to text.slice(pd_trimmed_tz, 0, length(pd_trimmed_tz) - 1)
            end
            set pd_sep to text.index_of(pd_trimmed_tz, " ")
            if pd_sep is nothing then
                set pd_sep to text.index_of(pd_trimmed_tz, "T")
            end
            if pd_sep is nothing then
                give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
            end
            set pd_date_part to text.slice(pd_trimmed_tz, 0, pd_sep)
            set pd_time_part to text.slice(pd_trimmed_tz, pd_sep + 1, length(pd_trimmed_tz) - pd_sep - 1)
            if is_date_shape(pd_date_part) is no then
                give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
            end
            if length(pd_time_part) is not 8 then
                give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
            end
            if text.slice(pd_time_part, 2, 1) is not ":" or text.slice(pd_time_part, 5, 1) is not ":" then
                give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
            end
            if is_digits_only(text.slice(pd_time_part, 0, 2), 2, 2) is no or is_digits_only(text.slice(pd_time_part, 3, 2), 2, 2) is no or is_digits_only(text.slice(pd_time_part, 6, 2), 2, 2) is no then
                give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
            end
        end
        set pd_parts to text.split(pd_date_part, "-")
        set pd_year to numeric_or(pd_parts[0], -1)
        set pd_month to numeric_or(pd_parts[1], -1)
        set pd_day to numeric_or(pd_parts[2], -1)
        if pd_year < 1 or pd_year > 9999 then
            give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': date is out of range."}
        end
        if pd_month < 1 or pd_month > 12 then
            give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
        end
        if pd_day < 1 or pd_day > days_in_utc_month(pd_year, pd_month) then
            give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
        end
        set pd_hour to 0
        set pd_minute to 0
        set pd_second to 0
        if pd_date_only is no then
            set pd_hour to numeric_or(text.slice(pd_time_part, 0, 2), -1)
            set pd_minute to numeric_or(text.slice(pd_time_part, 3, 2), -1)
            set pd_second to numeric_or(text.slice(pd_time_part, 6, 2), -1)
            if pd_hour < 0 or pd_hour > 23 or pd_minute < 0 or pd_minute > 59 or pd_second < 0 or pd_second > 59 then
                give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': use YYYY-MM-DD."}
            end
        end
        set pd_days to days_from_civil(pd_year, pd_month, pd_day)
        set pd_seconds to pd_days * DAY_SECONDS + pd_hour * 3600 + pd_minute * 60 + pd_second
        if valid_timestamp(pd_seconds) is nothing then
            give back {ok: no, value: nothing, message: "Cannot read deadline '" + sanitize_display(text) + "': date is out of range."}
        end
        give back {ok: yes, value: pd_seconds, message: ""}
    end
    to option_marked_arguments(arguments)
        set oma_before to []
        set oma_index to 0
        while oma_index < length(arguments)
            if arguments[oma_index] is "--" then
                set oma_after to skip(arguments, oma_index + 1)
                give back chain(oma_before, oma_after)
            end
            set oma_before to push(oma_before, arguments[oma_index])
            set oma_index to oma_index + 1
        end
        give back arguments
    end
    to parse_add_args(arguments)
        set words to []
        set raw_tags to []
        set tags to []
        set deadline to nothing
        set index to 0
        while index < length(arguments)
            set token to arguments[index]
            if token is "--tag" or token is "-t" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--tag needs a value."}
                end
                if trim(arguments[index]) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--tag needs a value."}
                end
                if length(raw_tags) >= MAX_TAGS_PER_TASK then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "Too many tags (max " + to_text(MAX_TAGS_PER_TASK) + ")."}
                end
                if text_byte_len(arguments[index]) > MAX_TAG_BYTES then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "Tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes)."}
                end
                set raw_tags to push(raw_tags, arguments[index])
            else if starts_with(token, "--tag=") then
                set raw_tag to text.slice(token, 6, length(token) - 6)
                if trim(raw_tag) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--tag needs a value."}
                end
                if length(raw_tags) >= MAX_TAGS_PER_TASK then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "Too many tags (max " + to_text(MAX_TAGS_PER_TASK) + ")."}
                end
                if text_byte_len(raw_tag) > MAX_TAG_BYTES then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "Tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes)."}
                end
                set raw_tags to push(raw_tags, raw_tag)
            else if token is "--due" or token is "-d" then
                set index to index + 1
                if index >= length(arguments) then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--due needs a date."}
                end
                if trim(arguments[index]) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--due needs a date."}
                end
                set parsed to parse_deadline(arguments[index])
                if parsed.ok is no then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: parsed.message}
                end
                set deadline to parsed.value
            else if starts_with(token, "--due=") then
                set raw_due to text.slice(token, 6, length(token) - 6)
                if trim(raw_due) is "" then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: "--due needs a date."}
                end
                set parsed to parse_deadline(raw_due)
                if parsed.ok is no then
                    give back {ok: no, title: "", tags: [], deadline: nothing, message: parsed.message}
                end
                set deadline to parsed.value
            else if token is "--" then
                set index to index + 1
                while index < length(arguments)
                    set words to push(words, arguments[index])
                    set index to index + 1
                end
            else if starts_with(token, "-") and token is not "-" then
                give back {ok: no, title: "", tags: [], deadline: nothing, message: "Unknown option: " + sanitize_display(token)}
            else
                set words to push(words, token)
            end
            set index to index + 1
        end
        set title to trim(join(words, " "))
        if title is "" then
            give back {ok: no, title: "", tags: [], deadline: nothing, message: "A task title is required."}
        end
        if length(bytes.from_text(title)) > MAX_TITLE_BYTES then
            give back {ok: no, title: "", tags: [], deadline: nothing, message: "Task title is too long (max " + to_text(MAX_TITLE_BYTES) + " bytes)."}
        end
        set checked_tags to normalize_tags_checked(raw_tags)
        if checked_tags.ok is no then
            give back {ok: no, title: "", tags: [], deadline: nothing, message: checked_tags.message}
        end
        set tags to checked_tags.tags
        give back {ok: yes, title: title, tags: tags, deadline: deadline, message: ""}
    end
    to parse_import_args(arguments)
        set pia_file to nothing
        set pia_replace to no
        set pia_index to 0
        while pia_index < length(arguments)
            set pia_token to arguments[pia_index]
            if pia_token is "--replace" then
                set pia_replace to yes
            else if pia_token is "--" then
                if pia_index + 1 < length(arguments) then
                    if pia_file is not nothing then
                        give back {ok: no, file: nothing, replace: pia_replace, message: "The import command takes at most one file path."}
                    end
                    set pia_file to arguments[pia_index + 1]
                    if pia_index + 2 < length(arguments) then
                        give back {ok: no, file: nothing, replace: pia_replace, message: "The import command takes at most one file path."}
                    end
                end
                set pia_index to length(arguments)
            else if starts_with(pia_token, "--") then
                give back {ok: no, file: nothing, replace: pia_replace, message: "Unknown option: " + sanitize_display(pia_token)}
            else
                if pia_file is not nothing then
                    give back {ok: no, file: nothing, replace: pia_replace, message: "The import command takes at most one file path."}
                end
                set pia_file to pia_token
            end
            set pia_index to pia_index + 1
        end
        if pia_file is nothing then
            give back {ok: no, file: nothing, replace: pia_replace, message: "import needs a file path."}
        end
        if trim(pia_file) is "" then
            give back {ok: no, file: nothing, replace: pia_replace, message: "import needs a file path."}
        end
        give back {ok: yes, file: pia_file, replace: pia_replace, message: ""}
    end
    to parse_file_command_args(arguments)
        set pfc_file to nothing
        set pfc_index to 0
        while pfc_index < length(arguments)
            set pfc_token to arguments[pfc_index]
            if pfc_token is "--" then
                if pfc_index + 1 < length(arguments) then
                    if pfc_file is not nothing then
                        give back {ok: no, file: nothing, message: "The command takes at most one file path."}
                    end
                    set pfc_file to arguments[pfc_index + 1]
                    if pfc_index + 2 < length(arguments) then
                        give back {ok: no, file: nothing, message: "The command takes at most one file path."}
                    end
                end
                set pfc_index to length(arguments)
            else if starts_with(pfc_token, "-") and pfc_token is not "-" then
                give back {ok: no, file: nothing, message: "Unknown option: " + sanitize_display(pfc_token)}
            else
                if pfc_file is not nothing then
                    give back {ok: no, file: nothing, message: "The command takes at most one file path."}
                end
                set pfc_file to pfc_token
            end
            set pfc_index to pfc_index + 1
        end
        if pfc_file is not nothing then
            if trim(pfc_file) is "" then
                give back {ok: no, file: nothing, message: "The command needs a non-empty file path."}
            end
        end
        give back {ok: yes, file: pfc_file, message: ""}
    end
    to list_error(message)
        give back {ok: no, status: "pending", tag: nothing, overdue: no, due_before: nothing, search: nothing, sort_field: "none", descending: no, limit: nothing, message: message}
    end
    to parse_sort_field(text)
        set psf_clean to lowercase(trim(text))
        if psf_clean is "id" or psf_clean is "title" or psf_clean is "created" then
            give back {ok: yes, value: psf_clean, message: ""}
        end
        if psf_clean is "due" or psf_clean is "deadline" then
            give back {ok: yes, value: "due", message: ""}
        end
        if psf_clean is "status" then
            give back {ok: yes, value: "status", message: ""}
        end
        if psf_clean is "none" then
            give back {ok: yes, value: "none", message: ""}
        end
        give back {ok: no, value: "none", message: "Unknown sort field '" + sanitize_display(text) + "': use id, title, created, due, or status."}
    end
    to parse_limit(text)
        set pl_clean to trim(text)
        if regex.is_match(pl_clean, "^[0-9]+$") is no then
            give back {ok: no, value: nothing, message: "Limit must be a non-negative whole number."}
        end
        set pl_value to nothing
        try
            set pl_value to to_number(pl_clean)
        catch error
            set pl_value to nothing
        end
        if pl_value is nothing then
            give back {ok: no, value: nothing, message: "Limit must be a non-negative whole number."}
        end
        if pl_value > MAX_TASK_ID then
            give back {ok: no, value: nothing, message: "Limit is too large."}
        end
        give back {ok: yes, value: pl_value, message: ""}
    end
    to parse_seconds_value(text, name)
        set psv_clean to trim(text)
        if regex.is_match(psv_clean, "^[0-9]+(\\.[0-9]+)?$") is no then
            give back {ok: no, value: 0, message: name + " needs a non-negative number."}
        end
        set psv_value to nothing
        try
            set psv_value to to_number(psv_clean)
        catch error
            set psv_value to nothing
        end
        if psv_value is nothing then
            give back {ok: no, value: 0, message: name + " needs a non-negative number."}
        end
        if psv_value > MAX_LOCK_WAIT then
            set psv_value to MAX_LOCK_WAIT
        end
        give back {ok: yes, value: psv_value, message: ""}
    end
    to parse_list_args(arguments)
        set pls_status to "pending"
        set pls_tag to nothing
        set pls_overdue to no
        set pls_due_before to nothing
        set pls_search to nothing
        set pls_sort_field to "none"
        set pls_descending to no
        set pls_limit to nothing
        set pls_index to 0
        while pls_index < length(arguments)
            set pls_token to arguments[pls_index]
            if pls_token is "--all" or pls_token is "-a" then
                set pls_status to "all"
            else if pls_token is "--done" then
                set pls_status to "done"
            else if pls_token is "--pending" then
                set pls_status to "pending"
            else if pls_token is "--overdue" then
                set pls_overdue to yes
            else if pls_token is "--tag" or pls_token is "-t" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--tag needs a value.")
                end
                if trim(arguments[pls_index]) is "" then
                    give back list_error("--tag needs a value.")
                end
                set pls_tag to arguments[pls_index]
            else if starts_with(pls_token, "--tag=") then
                set pls_raw_tag to text.slice(pls_token, 6, length(pls_token) - 6)
                if trim(pls_raw_tag) is "" then
                    give back list_error("--tag needs a value.")
                end
                set pls_tag to pls_raw_tag
            else if pls_token is "--search" or pls_token is "-s" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--search needs a value.")
                end
                if trim(arguments[pls_index]) is "" then
                    give back list_error("--search needs a value.")
                end
                set pls_search to arguments[pls_index]
            else if starts_with(pls_token, "--search=") then
                set pls_raw_search to text.slice(pls_token, 9, length(pls_token) - 9)
                if trim(pls_raw_search) is "" then
                    give back list_error("--search needs a value.")
                end
                set pls_search to pls_raw_search
            else if pls_token is "--sort" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--sort needs a field.")
                end
                set pls_parsed_sort to parse_sort_field(arguments[pls_index])
                if pls_parsed_sort.ok is no then
                    give back list_error(pls_parsed_sort.message)
                end
                set pls_sort_field to pls_parsed_sort.value
            else if starts_with(pls_token, "--sort=") then
                set pls_raw_sort to text.slice(pls_token, 7, length(pls_token) - 7)
                set pls_parsed_sort to parse_sort_field(pls_raw_sort)
                if pls_parsed_sort.ok is no then
                    give back list_error(pls_parsed_sort.message)
                end
                set pls_sort_field to pls_parsed_sort.value
            else if pls_token is "--reverse" or pls_token is "--desc" or pls_token is "-r" then
                set pls_descending to yes
            else if pls_token is "--asc" then
                set pls_descending to no
            else if pls_token is "--limit" or pls_token is "-n" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--limit needs a number.")
                end
                set pls_parsed_limit to parse_limit(arguments[pls_index])
                if pls_parsed_limit.ok is no then
                    give back list_error(pls_parsed_limit.message)
                end
                set pls_limit to pls_parsed_limit.value
            else if starts_with(pls_token, "--limit=") then
                set pls_raw_limit to text.slice(pls_token, 8, length(pls_token) - 8)
                set pls_parsed_limit to parse_limit(pls_raw_limit)
                if pls_parsed_limit.ok is no then
                    give back list_error(pls_parsed_limit.message)
                end
                set pls_limit to pls_parsed_limit.value
            else if pls_token is "--due" or pls_token is "-d" then
                set pls_index to pls_index + 1
                if pls_index >= length(arguments) then
                    give back list_error("--due needs a date.")
                end
                set pls_parsed to parse_deadline(arguments[pls_index])
                if pls_parsed.ok is no then
                    give back list_error(pls_parsed.message)
                end
                if pls_parsed.value is nothing then
                    give back list_error("--due needs a date, not 'none'.")
                end
                set pls_due_before to pls_parsed.value + DAY_SECONDS
            else if starts_with(pls_token, "--due=") then
                set pls_raw_due to text.slice(pls_token, 6, length(pls_token) - 6)
                set pls_parsed to parse_deadline(pls_raw_due)
                if pls_parsed.ok is no then
                    give back list_error(pls_parsed.message)
                end
                if pls_parsed.value is nothing then
                    give back list_error("--due needs a date, not 'none'.")
                end
                set pls_due_before to pls_parsed.value + DAY_SECONDS
            else if pls_token is "--" then
                if pls_index + 1 < length(arguments) then
                    give back list_error("Unexpected argument: " + sanitize_display(arguments[pls_index + 1]) + ".")
                end
                set pls_index to length(arguments)
            else
                give back list_error("Unknown option: " + sanitize_display(pls_token))
            end
            set pls_index to pls_index + 1
        end
        give back {ok: yes, status: pls_status, tag: pls_tag, overdue: pls_overdue, due_before: pls_due_before, search: pls_search, sort_field: pls_sort_field, descending: pls_descending, limit: pls_limit, message: ""}
    end
    to stats_record(sr_store, sr_now)
        set sr_tags to all_tags(sr_store)
        give back {total: length(sr_store.tasks), pending: length(query_tasks(sr_store, "pending", nothing, no, nothing, sr_now)), done: length(query_tasks(sr_store, "done", nothing, no, nothing, sr_now)), overdue: length(query_tasks(sr_store, "pending", nothing, yes, nothing, sr_now)), tags: sr_tags, tag_count: length(sr_tags)}
    end
    to usage()
        give back "todo_cli - a small task manager with tags and deadlines\n\nUsage:\n  rb run src/todo_cli.rb [--file STORE] [--json] [--quiet] <command> [options]\n\nCommands:\n  add <title...> [--tag TAG]... [--due DATE]   Add a task\n  list [options]                                List tasks\n  search <text>                                 Search titles and tags\n  show <id>                                     Show one task\n  done <id>                                     Mark a task done\n  undo <id>                                     Mark a task pending\n  edit <id> <title...>                          Rename a task\n  tag <id> <tag...>                             Add tags\n  untag <id> <tag>                              Remove a tag\n  retag <old> <new>                             Rename a tag everywhere\n  due <id> <date|none>                          Set or clear a deadline\n  duplicate <id>                                Clone a task as pending\n  remove <id>                                   Delete a task\n  clear                                         Delete completed tasks\n  tags                                          List all tags\n  stats                                         Show counts\n  import FILE [--replace]                       Merge or replace from a JSON store\n  export [FILE]                                 Print or write the JSON store\n  backup [FILE]                                 Copy the store to FILE or <store>.bak\n  restore [FILE]                                Replace the store from FILE or <store>.bak\n  check | doctor                                Validate the store and report backup health\n  version                                       Show the version\n  help                                          Show this help\n\nGlobal options:\n  --file STORE | -f STORE      Use STORE instead of .todo_cli.json\n  --json                       Machine-readable output for list/show/stats/tags/check\n  --quiet | -q                 Suppress normal output\n  --no-lock                    Skip the cooperative store lock\n  --lock-timeout SECONDS       Wait up to SECONDS for a busy store lock\n  --lock-poll SECONDS          Seconds between lock attempts (default 0.05)\n  --backup                     Rotate <store>.bak before saving (default)\n  --no-backup                  Keep the existing <store>.bak unchanged\n  --dry-run                    Validate a mutation without saving the store\n  --                           End option parsing for literal dash arguments\n\nList options:\n  --all | --pending | --done   Choose a status (default: pending)\n  --tag TAG                    Only tasks carrying TAG\n  --search TEXT | -s TEXT      Only tasks whose title or tags contain TEXT\n  --overdue                    Only overdue tasks\n  --due DATE                   Tasks due on or before DATE\n  --sort FIELD                 Sort by id, title, created, due, or status\n  --reverse | --desc           Reverse the sort order\n  --limit N | -n N             Show at most N tasks\n\nDates are written YYYY-MM-DD. The default store is .todo_cli.json.\nStore updates are atomic and guarded by a cooperative lock file."
    end
    to command_error(store, message)
        give back {ok: no, store: store, output: "", changed: no, warnings: [], message: sanitize_display(message)}
    end
    to command_success(store, output, changed)
        give back {ok: yes, store: store, output: sanitize_output(output), changed: changed, warnings: [], message: ""}
    end
    to dispatch(store, arguments, now)
        give back dispatch_with_dry_run(store, arguments, now, no)
    end
    to dispatch_with_dry_run(store, arguments, now, dry_run)
        give back dispatch_with_dry_run_at(store, arguments, now, dry_run, "")
    end
    to dispatch_with_dry_run_at(store, arguments, now, dry_run, store_path)
        if length(arguments) is 0 then
            set parsed to parse_list_args([])
            set tasks to select_tasks(store, parsed, now)
            give back command_success(store, format_tasks(tasks, now), no)
        end
        set command to lowercase(arguments[0])
        set rest to skip(arguments, 1)
        if command is "help" or command is "--help" or command is "-h" then
            if length(rest) > 0 then
                give back command_error(store, "The help command takes no arguments.")
            end
            give back command_success(store, usage(), no)
        end
        if command is "version" or command is "--version" or command is "-V" then
            if length(rest) > 0 then
                give back command_error(store, "The version command takes no arguments.")
            end
            give back command_success(store, APP_NAME + " " + APP_VERSION, no)
        end
        if command is "add" or command is "new" then
            set parsed to parse_add_args(rest)
            if parsed.ok is no then
                give back command_error(store, parsed.message)
            end
            if length(store.tasks) >= MAX_TASKS then
                give back command_error(store, "Too many tasks (max " + to_text(MAX_TASKS) + ").")
            end
            set updated to add_task(store, parsed.title, parsed.tags, parsed.deadline, now)
            set task to updated.tasks[length(updated.tasks) - 1]
            give back command_success(updated, "Added #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "duplicate" or command is "clone" then
            if length(rest) is 0 then
                give back command_error(store, "duplicate needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The duplicate command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if length(store.tasks) >= MAX_TASKS then
                give back command_error(store, "Too many tasks (max " + to_text(MAX_TASKS) + ").")
            end
            set duplicate_source_id to task.id
            set duplicate_source_title to task.title
            set updated to duplicate_task(store, duplicate_source_id, now)
            set copy to updated.tasks[length(updated.tasks) - 1]
            give back command_success(updated, "Duplicated #" + to_text(duplicate_source_id) + " as #" + to_text(copy.id) + ": " + sanitize_display(duplicate_source_title), yes)
        end
        if command is "list" or command is "ls" then
            set parsed to parse_list_args(rest)
            if parsed.ok is no then
                give back command_error(store, parsed.message)
            end
            set tasks to select_tasks(store, parsed, now)
            give back command_success(store, format_tasks(tasks, now), no)
        end
        if command is "search" or command is "find" then
            set query_tokens to option_marked_arguments(rest)
            if length(query_tokens) is 0 then
                give back command_error(store, "search needs some text.")
            end
            set query to trim(join(query_tokens, " "))
            if query is "" then
                give back command_error(store, "search needs some text.")
            end
            set found to search_tasks(store.tasks, query)
            give back command_success(store, format_tasks(found, now), no)
        end
        if command is "show" then
            if length(rest) is 0 then
                give back command_error(store, "show needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The show command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            give back command_success(store, format_task(task, now), no)
        end
        if command is "done" or command is "complete" then
            if length(rest) is 0 then
                give back command_error(store, "done needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The done command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if task.done is yes then
                give back command_success(store, "Task #" + to_text(task.id) + " is already done.", no)
            end
            set updated to complete_task(store, task.id, now)
            give back command_success(updated, "Completed #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "undo" or command is "uncomplete" then
            if length(rest) is 0 then
                give back command_error(store, "undo needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The undo command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if task.done is no then
                give back command_success(store, "Task #" + to_text(task.id) + " is already pending.", no)
            end
            set updated to reopen_task(store, task.id)
            give back command_success(updated, "Reopened #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "edit" or command is "rename" then
            if length(rest) < 2 then
                give back command_error(store, "edit needs a task id and a new title.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set title to trim(join(option_marked_arguments(skip(rest, 1)), " "))
            if title is "" then
                give back command_error(store, "A new title is required.")
            end
            if length(bytes.from_text(title)) > MAX_TITLE_BYTES then
                give back command_error(store, "Task title is too long (max " + to_text(MAX_TITLE_BYTES) + " bytes).")
            end
            set updated to rename_task(store, task.id, title)
            give back command_success(updated, "Renamed #" + to_text(task.id) + ": " + sanitize_display(title), yes)
        end
        if command is "tag" then
            if length(rest) < 2 then
                give back command_error(store, "tag needs a task id and at least one tag.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set tag_tokens to option_marked_arguments(skip(rest, 1))
            if length(tag_tokens) > MAX_TAGS_PER_TASK then
                give back command_error(store, "Too many tags (max " + to_text(MAX_TAGS_PER_TASK) + ").")
            end
            set checked_tags to normalize_tags_checked(tag_tokens)
            if checked_tags.ok is no then
                give back command_error(store, checked_tags.message)
            end
            set tags to checked_tags.tags
            if length(tags) is 0 then
                give back command_error(store, "At least one non-empty tag is required.")
            end
            set combined_tags to normalize_tags(chain(task.tags, tags))
            if length(combined_tags) > MAX_TAGS_PER_TASK then
                give back command_error(store, "Too many tags (max " + to_text(MAX_TAGS_PER_TASK) + ").")
            end
            set fresh_tags to []
            for each fresh_tag in tags
                if not (fresh_tag is in task.tags) then
                    set fresh_tags to push(fresh_tags, fresh_tag)
                end
            end
            if length(fresh_tags) is 0 then
                give back command_success(store, "Task #" + to_text(task.id) + " already has tag(s): " + join(sanitize_texts(tags), ",") + ".", no)
            end
            set updated to add_task_tags(store, task.id, tags)
            give back command_success(updated, "Tagged #" + to_text(task.id) + ": " + join(sanitize_texts(tags), ","), yes)
        end
        if command is "untag" then
            if length(rest) < 2 then
                give back command_error(store, "untag needs a task id and a tag.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set untag_tokens to option_marked_arguments(skip(rest, 1))
            if length(untag_tokens) is 0 then
                give back command_error(store, "untag needs a tag.")
            end
            if length(untag_tokens) > 1 then
                give back command_error(store, "The untag command takes one task id and one tag.")
            end
            if length(bytes.from_text(untag_tokens[0])) > MAX_TAG_BYTES then
                give back command_error(store, "Tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes).")
            end
            set target_tag to lowercase(trim(untag_tokens[0]))
            if target_tag is "" then
                give back command_error(store, "untag needs a non-empty tag.")
            end
            if not (target_tag is in task.tags) then
                give back command_success(store, "Task #" + to_text(task.id) + " does not have tag '" + sanitize_display(target_tag) + "'.", no)
            end
            set updated to remove_task_tag(store, task.id, target_tag)
            give back command_success(updated, "Removed tag '" + sanitize_display(target_tag) + "' from #" + to_text(task.id) + ".", yes)
        end
        if command is "retag" then
            if length(rest) < 2 then
                give back command_error(store, "retag needs an old tag and a new tag.")
            end
            if length(rest) > 2 then
                give back command_error(store, "The retag command takes exactly an old tag and a new tag.")
            end
            if length(bytes.from_text(rest[0])) > MAX_TAG_BYTES or length(bytes.from_text(rest[1])) > MAX_TAG_BYTES then
                give back command_error(store, "Tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes).")
            end
            set old_tag to lowercase(trim(rest[0]))
            set new_tag to lowercase(trim(rest[1]))
            if old_tag is "" then
                give back command_error(store, "retag needs a non-empty old tag.")
            end
            if new_tag is "" then
                give back command_error(store, "retag needs a non-empty new tag.")
            end
            if length(bytes.from_text(old_tag)) > MAX_TAG_BYTES or length(bytes.from_text(new_tag)) > MAX_TAG_BYTES then
                give back command_error(store, "Tag is too long (max " + to_text(MAX_TAG_BYTES) + " bytes).")
            end
            set found_any to no
            for each existing_task in store.tasks
                if old_tag is in existing_task.tags then
                    set found_any to yes
                end
            end
            if found_any is no then
                give back command_success(store, "No task has tag '" + sanitize_display(old_tag) + "'.", no)
            end
            if old_tag is new_tag then
                give back command_success(store, "Tag '" + sanitize_display(old_tag) + "' is already named that.", no)
            end
            for each rt_check_task in store.tasks
                set rt_combined to []
                for each rt_check_tag in rt_check_task.tags
                    if rt_check_tag is old_tag then
                        if not (new_tag is in rt_combined) then
                            set rt_combined to push(rt_combined, new_tag)
                        end
                    else
                        if not (rt_check_tag is in rt_combined) then
                            set rt_combined to push(rt_combined, rt_check_tag)
                        end
                    end
                end
                if length(rt_combined) > MAX_TAGS_PER_TASK then
                    give back command_error(store, "Too many tags (max " + to_text(MAX_TAGS_PER_TASK) + ").")
                end
            end
            set updated to rename_tag(store, old_tag, new_tag)
            give back command_success(updated, "Renamed tag '" + sanitize_display(old_tag) + "' to '" + sanitize_display(new_tag) + "'.", yes)
        end
        if command is "due" or command is "deadline" then
            if length(rest) < 2 then
                give back command_error(store, "due needs a task id and a date or 'none'.")
            end
            if length(rest) > 2 then
                give back command_error(store, "The due command takes one task id and one date.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            if trim(rest[1]) is "" then
                give back command_error(store, "due needs a date or 'none'.")
            end
            set parsed_due to parse_deadline(rest[1])
            if parsed_due.ok is no then
                give back command_error(store, parsed_due.message)
            end
            set updated to set_task_deadline(store, task.id, parsed_due.value)
            if parsed_due.value is nothing then
                give back command_success(updated, "Cleared deadline for #" + to_text(task.id) + ".", yes)
            end
            give back command_success(updated, "Set deadline for #" + to_text(task.id) + ": " + format_timestamp(parsed_due.value, "%Y-%m-%d"), yes)
        end
        if command is "remove" or command is "delete" or command is "rm" then
            if length(rest) is 0 then
                give back command_error(store, "remove needs a task id.")
            end
            if length(rest) > 1 then
                give back command_error(store, "The remove command takes exactly one task id.")
            end
            set parsed_id to parse_positive_id(rest[0])
            if parsed_id.ok is no then
                give back command_error(store, parsed_id.message)
            end
            set task to find_task(store, parsed_id.value)
            if task is nothing then
                give back command_error(store, "No task with id " + to_text(parsed_id.value) + ".")
            end
            set updated to remove_task(store, task.id)
            give back command_success(updated, "Removed #" + to_text(task.id) + ": " + sanitize_display(task.title), yes)
        end
        if command is "clear" then
            if length(rest) > 0 then
                give back command_error(store, "The clear command takes no arguments.")
            end
            set before to length(store.tasks)
            set updated to clear_completed(store)
            set removed to before - length(updated.tasks)
            if removed is 0 then
                give back command_success(store, "Removed 0 completed task(s).", no)
            end
            give back command_success(updated, "Removed " + to_text(removed) + " completed task(s).", yes)
        end
        if command is "import" then
            set import_args to parse_import_args(rest)
            if import_args.ok is no then
                give back command_error(store, import_args.message)
            end
            if files.exists(import_args.file) is no then
                give back command_error(store, "Cannot import '" + sanitize_display(import_args.file) + "': file does not exist.")
            end
            if path_is_directory(import_args.file) is yes then
                give back command_error(store, "Cannot import '" + sanitize_display(import_args.file) + "': path is a directory.")
            end
            if path_is_special_device(import_args.file) is yes then
                give back command_error(store, "Cannot import '" + sanitize_display(import_args.file) + "': path is not a regular file.")
            end
            set imported to load_store(import_args.file)
            if imported.ok is no then
                give back command_error(store, imported.message)
            end
            set incoming to imported.store
            set import_count to length(incoming.tasks)
            if import_args.replace is yes then
                give back command_success(incoming, "Imported " + to_text(import_count) + " task(s) from " + sanitize_display(import_args.file) + " (replaced existing tasks).", yes)
            end
            if import_count is 0 then
                give back command_success(store, "Imported 0 task(s) from " + sanitize_display(import_args.file) + ".", no)
            end
            if length(store.tasks) + import_count > MAX_TASKS then
                give back command_error(store, "Too many tasks after import (max " + to_text(MAX_TASKS) + ").")
            end
            set merged to merge_stores(store, incoming)
            give back command_success(merged, "Imported " + to_text(import_count) + " task(s) from " + sanitize_display(import_args.file) + ".", yes)
        end
        if command is "export" then
            if length(rest) > 1 then
                give back command_error(store, "The export command takes at most one file path.")
            end
            set text to safe_json(store)
            if length(rest) > 0 then
                if dry_run is yes then
                    give back command_error(store, "export FILE cannot be used with --dry-run.")
                end
                set exp_alias_error to export_path_error(rest[0], store_path)
                if exp_alias_error is not "" then
                    give back command_error(store, exp_alias_error)
                end
                set saved to save_store(rest[0], store)
                if saved.ok is no then
                    give back command_error(store, saved.message)
                end
                give back command_success(store, "Exported " + to_text(length(store.tasks)) + " task(s) to " + sanitize_display(rest[0]) + ".", no)
            end
            give back command_success(store, text, no)
        end
        if command is "tags" then
            if length(rest) > 0 then
                give back command_error(store, "The tags command takes no arguments.")
            end
            set tags to all_tags(store)
            if length(tags) is 0 then
                give back command_success(store, "No tags.", no)
            end
            give back command_success(store, join(sanitize_texts(tags), "\n"), no)
        end
        if command is "stats" then
            if length(rest) > 0 then
                give back command_error(store, "The stats command takes no arguments.")
            end
            give back command_success(store, format_stats(store, now), no)
        end
        give back command_error(store, "Unknown command '" + sanitize_display(command) + "'. Try 'help'.")
    end
    to dispatch_with_options(dwo_store, dwo_arguments, dwo_now, dwo_options)
        give back dispatch_with_options_at(dwo_store, dwo_arguments, dwo_now, dwo_options, "")
    end
    to dispatch_with_options_at(dwo_store, dwo_arguments, dwo_now, dwo_options, dwo_store_path)
        if dwo_options.json is no then
            give back dispatch_with_dry_run_at(dwo_store, dwo_arguments, dwo_now, dwo_options.dry_run, dwo_store_path)
        end
        if length(dwo_arguments) is 0 then
            set dwo_parsed to parse_list_args([])
            set dwo_tasks to select_tasks(dwo_store, dwo_parsed, dwo_now)
            give back command_success(dwo_store, safe_json({tasks: dwo_tasks, count: length(dwo_tasks)}), no)
        end
        set dwo_command to lowercase(dwo_arguments[0])
        set dwo_rest to skip(dwo_arguments, 1)
        if dwo_command is "list" or dwo_command is "ls" then
            set dwo_parsed to parse_list_args(dwo_rest)
            if dwo_parsed.ok is no then
                give back command_error(dwo_store, dwo_parsed.message)
            end
            set dwo_tasks to select_tasks(dwo_store, dwo_parsed, dwo_now)
            give back command_success(dwo_store, safe_json({tasks: dwo_tasks, count: length(dwo_tasks)}), no)
        end
        if dwo_command is "search" or dwo_command is "find" then
            set dwo_query_tokens to option_marked_arguments(dwo_rest)
            if length(dwo_query_tokens) is 0 then
                give back command_error(dwo_store, "search needs some text.")
            end
            set dwo_query to trim(join(dwo_query_tokens, " "))
            if dwo_query is "" then
                give back command_error(dwo_store, "search needs some text.")
            end
            set dwo_found to search_tasks(dwo_store.tasks, dwo_query)
            give back command_success(dwo_store, safe_json({tasks: dwo_found, count: length(dwo_found)}), no)
        end
        if dwo_command is "show" then
            if length(dwo_rest) is 0 then
                give back command_error(dwo_store, "show needs a task id.")
            end
            if length(dwo_rest) > 1 then
                give back command_error(dwo_store, "The show command takes exactly one task id.")
            end
            set dwo_parsed_id to parse_positive_id(dwo_rest[0])
            if dwo_parsed_id.ok is no then
                give back command_error(dwo_store, dwo_parsed_id.message)
            end
            set dwo_task to find_task(dwo_store, dwo_parsed_id.value)
            if dwo_task is nothing then
                give back command_error(dwo_store, "No task with id " + to_text(dwo_parsed_id.value) + ".")
            end
            give back command_success(dwo_store, safe_json(dwo_task), no)
        end
        if dwo_command is "tags" then
            if length(dwo_rest) > 0 then
                give back command_error(dwo_store, "The tags command takes no arguments.")
            end
            give back command_success(dwo_store, safe_json({tags: all_tags(dwo_store)}), no)
        end
        if dwo_command is "stats" then
            if length(dwo_rest) > 0 then
                give back command_error(dwo_store, "The stats command takes no arguments.")
            end
            give back command_success(dwo_store, safe_json(stats_record(dwo_store, dwo_now)), no)
        end
        if dwo_command is "export" then
            if length(dwo_rest) > 1 then
                give back command_error(dwo_store, "The export command takes at most one file path.")
            end
            if length(dwo_rest) > 0 then
                if dwo_options.dry_run is yes then
                    give back command_error(dwo_store, "export FILE cannot be used with --dry-run.")
                end
                set dwo_exp_alias to export_path_error(dwo_rest[0], dwo_store_path)
                if dwo_exp_alias is not "" then
                    give back command_error(dwo_store, dwo_exp_alias)
                end
                set dwo_saved to save_store(dwo_rest[0], dwo_store)
                if dwo_saved.ok is no then
                    give back command_error(dwo_store, dwo_saved.message)
                end
                give back command_success(dwo_store, safe_json({path: dwo_rest[0], count: length(dwo_store.tasks), store: dwo_store}), no)
            end
            give back command_success(dwo_store, safe_json(dwo_store), no)
        end
        if dwo_command is "version" or dwo_command is "--version" or dwo_command is "-V" then
            if length(dwo_rest) > 0 then
                give back command_error(dwo_store, "The version command takes no arguments.")
            end
            give back command_success(dwo_store, safe_json({name: APP_NAME, version: APP_VERSION}), no)
        end
        give back dispatch_with_dry_run_at(dwo_store, dwo_arguments, dwo_now, dwo_options.dry_run, dwo_store_path)
    end
    to default_cli_options()
        give back {json: no, quiet: no, lock: yes, dry_run: no, file: nothing, lock_timeout: 0, lock_poll: 0.05, no_backup: no}
    end
    to parse_cli_options(arguments)
        set pco_options to default_cli_options()
        set pco_rest to []
        set pco_index to 0
        while pco_index < length(arguments)
            set pco_token to arguments[pco_index]
            if pco_token is "--file" or pco_token is "-f" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--file needs a path."}
                end
                set pco_options.file to arguments[pco_index + 1]
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--file=") then
                set pco_raw_file to text.slice(pco_token, 7, length(pco_token) - 7)
                if trim(pco_raw_file) is "" then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--file needs a path."}
                end
                set pco_options.file to pco_raw_file
                set pco_index to pco_index + 1
            else if pco_token is "--json" then
                set pco_options.json to yes
                set pco_index to pco_index + 1
            else if pco_token is "--quiet" or pco_token is "-q" then
                set pco_options.quiet to yes
                set pco_index to pco_index + 1
            else if pco_token is "--no-lock" then
                set pco_options.lock to no
                set pco_index to pco_index + 1
            else if pco_token is "--dry-run" then
                set pco_options.dry_run to yes
                set pco_index to pco_index + 1
            else if pco_token is "--backup" then
                set pco_options.no_backup to no
                set pco_index to pco_index + 1
            else if pco_token is "--no-backup" then
                set pco_options.no_backup to yes
                set pco_index to pco_index + 1
            else if pco_token is "--lock-timeout" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--lock-timeout needs a number."}
                end
                set pco_parsed_timeout to parse_seconds_value(arguments[pco_index + 1], "--lock-timeout")
                if pco_parsed_timeout.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_timeout.message}
                end
                set pco_options.lock_timeout to pco_parsed_timeout.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--lock-timeout=") then
                set pco_raw_timeout to text.slice(pco_token, 15, length(pco_token) - 15)
                set pco_parsed_timeout to parse_seconds_value(pco_raw_timeout, "--lock-timeout")
                if pco_parsed_timeout.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_timeout.message}
                end
                set pco_options.lock_timeout to pco_parsed_timeout.value
                set pco_index to pco_index + 1
            else if pco_token is "--lock-poll" then
                if pco_index + 1 >= length(arguments) then
                    give back {ok: no, options: pco_options, args: pco_rest, message: "--lock-poll needs a number."}
                end
                set pco_parsed_poll to parse_seconds_value(arguments[pco_index + 1], "--lock-poll")
                if pco_parsed_poll.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_poll.message}
                end
                set pco_options.lock_poll to pco_parsed_poll.value
                set pco_index to pco_index + 2
            else if starts_with(pco_token, "--lock-poll=") then
                set pco_raw_poll to text.slice(pco_token, 12, length(pco_token) - 12)
                set pco_parsed_poll to parse_seconds_value(pco_raw_poll, "--lock-poll")
                if pco_parsed_poll.ok is no then
                    give back {ok: no, options: pco_options, args: pco_rest, message: pco_parsed_poll.message}
                end
                set pco_options.lock_poll to pco_parsed_poll.value
                set pco_index to pco_index + 1
            else if pco_token is "--" then
                if length(pco_rest) is 0 then
                    set pco_rest to chain(pco_rest, skip(arguments, pco_index + 1))
                else
                    set pco_rest to chain(pco_rest, skip(arguments, pco_index))
                end
                set pco_index to length(arguments)
            else
                set pco_rest to push(pco_rest, pco_token)
                set pco_index to pco_index + 1
            end
        end
        give back {ok: yes, options: pco_options, args: pco_rest, message: ""}
    end
    to read_lock_retry_until(path, attempts, deadline)
        set rlr_last to read_lock(path)
        set rlr_try to 0
        while rlr_last.ok is no and (rlr_last.kind is "empty" or rlr_last.kind is "partial") and rlr_try < attempts
            set rlr_delay to 0.01 * (rlr_try + 1)
            if deadline is not nothing then
                set rlr_remaining to deadline - time_now_float()
                if rlr_remaining <= 0 then
                    break
                end
                if rlr_delay > rlr_remaining then
                    set rlr_delay to rlr_remaining
                end
            end
            time.sleep(rlr_delay)
            set rlr_last to read_lock(path)
            set rlr_try to rlr_try + 1
        end
        give back rlr_last
    end
    to read_lock_retry(path, attempts)
        give back read_lock_retry_until(path, attempts, nothing)
    end
    to unique_child_name(info, suffix)
        if not is_record(info) or info.ok is not yes then
            give back ""
        end
        set ucn_now to time.now()
        set ucn_stem to bounded_sibling_stem(info.name, suffix + ".", SIBLING_TAIL_RESERVE)
        set ucn_base to ucn_stem + to_text(current_pid()) + "." + to_text(ucn_now.seconds) + "." + to_text(ucn_now.nanoseconds)
        set ucn_attempt to 0
        while ucn_attempt < 100
            set ucn_candidate to ucn_base
            if ucn_attempt > 0 then
                set ucn_candidate to ucn_base + "-" + to_text(ucn_attempt)
            end
            if path_lstat_safe(join_path_text(info.parent, ucn_candidate)) is nothing then
                give back ucn_candidate
            end
            set ucn_attempt to ucn_attempt + 1
        end
        give back ""
    end
    to guard_owner_matches(owner, pid, session)
        if not is_record(owner) then
            give back no
        end
        if valid_lock_payload(owner) is no then
            give back no
        end
        if valid_task_id(pid) is nothing then
            give back no
        end
        if valid_lock_session(session) is no then
            give back no
        end
        if owner.pid is not pid then
            give back no
        end
        if owner.session is not session then
            give back no
        end
        give back yes
    end
    to guard_acquire(guard_path, pid, session, root)
        set ag_info to path_preflight_target(guard_path)
        if ag_info.ok is no then
            give back {ok: no, message: "lock guard path is not usable: " + ag_info.message}
        end
        set ag_leaf to path_leaf_regular_status(ag_info)
        if ag_leaf.ok is no or (ag_leaf.exists is yes and ag_leaf.regular is no) then
            give back {ok: no, message: "lock guard path is not a regular file"}
        end
        set ag_payload to lock_payload(pid, session)
        set ag_text to json.stringify(ag_payload) + "\n"
        set ag_attempt to 0
        while ag_attempt < 4
            set ag_created to anchored_create_exclusive_named(ag_info, ag_info.name, ag_text)
            if ag_created.ok is yes then
                give back {ok: yes, message: ""}
            end
            if ag_created.message is not "file already exists" then
                give back {ok: no, message: ag_created.message}
            end
            set ag_read to read_lock_retry(guard_path, 4)
            if ag_read.ok is no and ag_read.kind is "missing" then
                set ag_attempt to ag_attempt + 1
                // retry create directly
                // use while loop with continue emulation
                set ag_attempt to ag_attempt - 0
            else if ag_read.ok is yes and lock_owner_stale(ag_read.owner, root) is no then
                give back {ok: no, message: "lock recovery guard is held by a live process"}
            end
            if not (ag_read.ok is no and ag_read.kind is "missing") then
                set ag_leaf2 to path_leaf_regular_status(ag_info)
                if ag_leaf2.ok is no then
                    give back {ok: no, message: "lock guard path is no longer valid"}
                end
                if ag_leaf2.exists is yes and ag_leaf2.regular is no then
                    give back {ok: no, message: "lock guard path is not a regular file"}
                end
                if ag_leaf2.exists is yes then
                    set ag_tomb_name to unique_child_name(ag_info, ".guard")
                    if ag_tomb_name is "" then
                        give back {ok: no, message: "cannot allocate guard tombstone"}
                    end
                    set ag_renamed to anchored_rename_name(ag_info, ag_info.name, ag_tomb_name, no)
                    if ag_renamed.ok is yes then
                        set ag_tomb_path to join_path_text(ag_info.parent, ag_tomb_name)
                        set ag_tomb_read to read_lock(ag_tomb_path)
                        if ag_tomb_read.ok is yes and lock_owner_stale(ag_tomb_read.owner, root) is no then
                            anchored_rename_name(ag_info, ag_tomb_name, ag_info.name, no)
                            give back {ok: no, message: "lock recovery guard changed owner"}
                        end
                        anchored_delete_named(ag_info, ag_tomb_name)
                    end
                end
            end
            set ag_attempt to ag_attempt + 1
        end
        give back {ok: no, message: "lock recovery guard is busy"}
    end
    to release_guard_file(guard_path, pid, session)
        if not is_text(guard_path) or trim(guard_path) is "" then
            give back nothing
        end
        if valid_lock_session(session) is no then
            give back nothing
        end
        set rgf_current to read_lock(guard_path)
        if rgf_current.ok is no then
            give back nothing
        end
        if guard_owner_matches(rgf_current.owner, pid, session) is no then
            give back nothing
        end
        set rgf_info to path_preflight_target(guard_path)
        if rgf_info.ok is no then
            give back nothing
        end
        set rgf_leaf to path_leaf_regular_status(rgf_info)
        if rgf_leaf.ok is no or rgf_leaf.exists is no or rgf_leaf.regular is no then
            give back nothing
        end
        set rgf_tomb_name to unique_child_name(rgf_info, ".guard-release")
        if rgf_tomb_name is "" then
            give back nothing
        end
        set rgf_renamed to anchored_rename_name(rgf_info, rgf_info.name, rgf_tomb_name, no)
        if rgf_renamed.ok is no then
            give back nothing
        end
        set rgf_tomb_path to join_path_text(rgf_info.parent, rgf_tomb_name)
        set rgf_tomb_read to read_lock(rgf_tomb_path)
        if rgf_tomb_read.ok is no or guard_owner_matches(rgf_tomb_read.owner, pid, session) is no then
            if path_lstat_safe(guard_path) is nothing then
                anchored_rename_name(rgf_info, rgf_tomb_name, rgf_info.name, no)
            end
            give back nothing
        end
        anchored_delete_named(rgf_info, rgf_tomb_name)
        give back nothing
    end
    to remove_pending_marker_exact(pid, session, marker_path)
        if valid_lock_session(session) is no then
            give back no
        end
        set rpm_read to read_lock(marker_path)
        if rpm_read.ok is no then
            give back no
        end
        if guard_owner_matches(rpm_read.owner, pid, session) is no then
            give back no
        end
        set rpm_info to path_preflight_target(marker_path)
        if rpm_info.ok is no then
            give back no
        end
        set rpm_leaf to path_leaf_regular_status(rpm_info)
        if rpm_leaf.ok is no or rpm_leaf.exists is no or rpm_leaf.regular is no then
            give back no
        end
        set rpm_tomb_name to unique_child_name(rpm_info, ".pending-release")
        if rpm_tomb_name is "" then
            give back no
        end
        set rpm_renamed to anchored_rename_name(rpm_info, rpm_info.name, rpm_tomb_name, no)
        if rpm_renamed.ok is no then
            give back no
        end
        set rpm_tomb_path to join_path_text(rpm_info.parent, rpm_tomb_name)
        set rpm_tomb_read to read_lock(rpm_tomb_path)
        if rpm_tomb_read.ok is no then
            if path_lstat_safe(marker_path) is nothing then
                anchored_rename_name(rpm_info, rpm_tomb_name, rpm_info.name, no)
            end
            give back no
        end
        if guard_owner_matches(rpm_tomb_read.owner, pid, session) is no then
            if path_lstat_safe(marker_path) is nothing then
                anchored_rename_name(rpm_info, rpm_tomb_name, rpm_info.name, no)
            end
            give back no
        end
        anchored_delete_named(rpm_info, rpm_tomb_name)
        give back yes
    end
    to pending_payload_recent_live(owner, root)
        if not is_record(owner) then
            give back no
        end
        if valid_lock_payload(owner) is no then
            give back no
        end
        if pid_alive(owner.pid, root) is no then
            give back no
        end
        set ppr_now to time.now().seconds
        if ppr_now - owner.epoch > LOCK_PENDING_GRACE_SECONDS then
            give back no
        end
        if owner.epoch > ppr_now + 5 then
            give back no
        end
        give back yes
    end
    to reclaim_pending_marker(marker_path, pid, session)
        set rp_guard to marker_path + ".reclaim"
        set rp_guard_result to guard_acquire(rp_guard, pid, session, "/proc")
        if rp_guard_result.ok is no then
            give back {ok: no, live: yes, message: rp_guard_result.message}
        end
        set rp_current to read_lock(marker_path)
        if rp_current.ok is yes then
            if pending_payload_recent_live(rp_current.owner, "/proc") is yes then
                release_guard_file(rp_guard, pid, session)
                give back {ok: no, live: yes, message: "task store lock is being published"}
            end
        end
        if rp_current.ok is no and rp_current.kind is "missing" then
            release_guard_file(rp_guard, pid, session)
            give back {ok: yes, live: no, message: ""}
        end
        set rp_info to path_preflight_target(marker_path)
        if rp_info.ok is no then
            release_guard_file(rp_guard, pid, session)
            give back {ok: no, live: no, message: "pending marker path is unsafe"}
        end
        set rp_leaf to path_leaf_regular_status(rp_info)
        if rp_leaf.ok is no or rp_leaf.exists is no then
            release_guard_file(rp_guard, pid, session)
            give back {ok: yes, live: no, message: ""}
        end
        if rp_leaf.regular is no then
            release_guard_file(rp_guard, pid, session)
            give back {ok: no, live: no, message: "pending marker path is not a regular file"}
        end
        set rp_tomb_name to unique_child_name(rp_info, ".pending-stale")
        if rp_tomb_name is "" then
            release_guard_file(rp_guard, pid, session)
            give back {ok: no, live: no, message: "cannot allocate pending marker tombstone"}
        end
        set rp_renamed to anchored_rename_name(rp_info, rp_info.name, rp_tomb_name, no)
        if rp_renamed.ok is no then
            release_guard_file(rp_guard, pid, session)
            give back {ok: no, live: no, message: "cannot reclaim pending marker: " + rp_renamed.message}
        end
        set rp_tomb_path to join_path_text(rp_info.parent, rp_tomb_name)
        set rp_tomb_read to read_lock(rp_tomb_path)
        if rp_tomb_read.ok is yes and pending_payload_recent_live(rp_tomb_read.owner, "/proc") is yes then
            if path_lstat_safe(marker_path) is nothing then
                anchored_rename_name(rp_info, rp_tomb_name, rp_info.name, no)
            end
            release_guard_file(rp_guard, pid, session)
            give back {ok: no, live: yes, message: "task store lock is being published"}
        end
        anchored_delete_named(rp_info, rp_tomb_name)
        release_guard_file(rp_guard, pid, session)
        give back {ok: yes, live: no, message: ""}
    end
    to pending_lock_should_wait(path, pid, session)
        set plw_marker to path + ".pending"
        set plw_read to read_lock(plw_marker)
        if plw_read.ok is yes or plw_read.kind is not "missing" then
            if plw_read.ok is yes and pending_payload_recent_live(plw_read.owner, "/proc") is yes then
                give back yes
            end
            set plw_reclaim to reclaim_pending_marker(plw_marker, pid, session)
            if plw_reclaim.live is yes then
                give back yes
            end
            give back no
        end
        set plw_info to path_preflight_target(plw_marker)
        if plw_info.ok is no then
            give back no
        end
        set plw_leaf to path_leaf_regular_status(plw_info)
        if plw_leaf.ok is no then
            give back no
        end
        if plw_leaf.exists is yes and plw_leaf.regular is no then
            give back no
        end
        set plw_now to time.now().seconds
        set plw_text to json.stringify({pid: pid, session: session, epoch: plw_now}) + "\n"
        set plw_created to anchored_create_exclusive_named(plw_info, plw_info.name, plw_text)
        if plw_created.ok is yes then
            give back yes
        end
        set plw_after to read_lock(plw_marker)
        if plw_after.ok is yes and pending_payload_recent_live(plw_after.owner, "/proc") is yes then
            give back yes
        end
        give back no
    end
    to cleanup_pending_after_acquire(path, pid, session)
        set cpa_marker to path + ".pending"
        set cpa_read to read_lock(cpa_marker)
        if cpa_read.ok is yes then
            if guard_owner_matches(cpa_read.owner, pid, session) is yes then
                remove_pending_marker_exact(pid, session, cpa_marker)
            end
            give back nothing
        end
        if cpa_read.kind is not "missing" then
            reclaim_pending_marker(cpa_marker, pid, session)
        end
        give back nothing
    end
    to reclaim_stale_lock(path, pid, session, root)
        set rsl_guard to path + ".reclaim"
        set rsl_guard_result to guard_acquire(rsl_guard, pid, session, root)
        if rsl_guard_result.ok is no then
            give back {ok: no, message: "task store lock recovery is already in progress for " + sanitize_display(path)}
        end
        set rsl_info to path_preflight_target(path)
        if rsl_info.ok is no then
            release_guard_file(rsl_guard, pid, session)
            give back {ok: no, message: "cannot reclaim lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        set rsl_leaf to path_leaf_regular_status(rsl_info)
        if rsl_leaf.ok is no or (rsl_leaf.exists is yes and rsl_leaf.regular is no) then
            release_guard_file(rsl_guard, pid, session)
            give back {ok: no, message: "cannot reclaim lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        set rsl_current to read_lock(path)
        set rsl_was_corrupt to no
        if rsl_current.ok is no then
            if rsl_current.kind is "missing" then
                release_guard_file(rsl_guard, pid, session)
                give back {ok: yes, message: ""}
            end
            if rsl_current.kind is "io" or rsl_current.kind is "too_large" then
                release_guard_file(rsl_guard, pid, session)
                give back {ok: no, message: "cannot verify existing lock " + sanitize_display(path) + ": " + sanitize_display(rsl_current.message)}
            end
            set rsl_was_corrupt to yes
        else if lock_owner_stale(rsl_current.owner, root) is no then
            release_guard_file(rsl_guard, pid, session)
            give back {ok: no, message: lock_owner_message(rsl_current.owner, path)}
        end
        if rsl_leaf.exists is yes then
            set rsl_tomb_name to unique_child_name(rsl_info, ".stale")
            if rsl_tomb_name is "" then
                release_guard_file(rsl_guard, pid, session)
                give back {ok: no, message: "cannot reclaim stale lock " + sanitize_display(path) + ": no unique tombstone available"}
            end
            set rsl_renamed to anchored_rename_name(rsl_info, rsl_info.name, rsl_tomb_name, no)
            if rsl_renamed.ok is no then
                release_guard_file(rsl_guard, pid, session)
                give back {ok: no, message: "cannot reclaim stale lock " + sanitize_display(path) + ": " + sanitize_display(rsl_renamed.message)}
            end
            set rsl_tomb_path to join_path_text(rsl_info.parent, rsl_tomb_name)
            set rsl_tomb_read to read_lock(rsl_tomb_path)
            if rsl_tomb_read.ok is no then
                if rsl_tomb_read.kind is "io" or rsl_tomb_read.kind is "too_large" or rsl_was_corrupt is no then
                    if path_lstat_safe(path) is nothing then
                        anchored_rename_name(rsl_info, rsl_tomb_name, rsl_info.name, no)
                    end
                    release_guard_file(rsl_guard, pid, session)
                    give back {ok: no, message: "cannot verify detached stale lock " + sanitize_display(path) + ": " + sanitize_display(rsl_tomb_read.message)}
                end
            else if lock_owner_stale(rsl_tomb_read.owner, root) is no then
                if path_lstat_safe(path) is nothing then
                    anchored_rename_name(rsl_info, rsl_tomb_name, rsl_info.name, no)
                end
                release_guard_file(rsl_guard, pid, session)
                give back {ok: no, message: lock_owner_message(rsl_tomb_read.owner, path)}
            end
            set rsl_deleted to anchored_delete_named(rsl_info, rsl_tomb_name)
            if rsl_deleted.ok is no then
                release_guard_file(rsl_guard, pid, session)
                give back {ok: no, message: "cannot remove stale lock " + sanitize_display(path) + ": " + sanitize_display(rsl_deleted.message)}
            end
        end
        release_guard_file(rsl_guard, pid, session)
        give back {ok: yes, message: ""}
    end
    to acquire_lock(path, pid, session, root)
        give back acquire_lock_until(path, pid, session, root, nothing)
    end
    to acquire_lock_until(path, pid, session, root, deadline)
        if deadline is not nothing then
            if time_now_float() >= deadline then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "task store lock " + sanitize_display(path) + " is busy (deadline reached)"}
            end
        end
        if not is_text(path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if trim(path) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if valid_task_id(pid) is nothing then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock owner pid is invalid"}
        end
        if valid_lock_session(session) is no then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock owner session token is invalid"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        set al_info to path_preflight_target(path)
        if al_info.ok is no then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        set al_leaf_status to path_leaf_regular_status(al_info)
        if al_leaf_status.ok is no or (al_leaf_status.exists is yes and al_leaf_status.regular is no) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        set al_stale to no
        set al_attempt to 0
        while al_attempt < 4
            if deadline is not nothing and al_stale is no then
                if time_now_float() >= deadline then
                    give back {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "task store lock " + sanitize_display(path) + " is busy (deadline reached)"}
                end
            end
            set al_payload to lock_payload(pid, session)
            set al_text to json.stringify(al_payload) + "\n"
            set al_created to anchored_create_exclusive_named(al_info, al_info.name, al_text)
            if al_created.ok is yes then
                cleanup_pending_after_acquire(path, pid, session)
                set al_verify to read_lock(path)
                if al_verify.ok is yes then
                    if guard_owner_matches(al_verify.owner, pid, session) is no then
                        remove_pending_marker_exact(pid, session, path + ".pending")
                        give back {ok: no, acquired: no, stale: al_stale, owner: al_verify.owner, message: "lock ownership changed after creation"}
                    end
                else
                    remove_pending_marker_exact(pid, session, path + ".pending")
                    give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot verify lock after creation"}
                end
                give back {ok: yes, acquired: yes, stale: al_stale, owner: al_payload, message: ""}
            end
            if al_created.message is not "file already exists" then
                if path_lstat_safe(path) is nothing then
                    give back {ok: no, acquired: no, stale: al_stale, owner: al_payload, message: "cannot write lock " + sanitize_display(path) + ": unable to create lock file"}
                end
            end
            if path_is_special_device(path) is yes then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + sanitize_display(path) + ": path is not a regular file"}
            end
            set al_leaf_now to path_leaf_regular_status(al_info)
            if al_leaf_now.ok is no or (al_leaf_now.exists is yes and al_leaf_now.regular is no) then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot write lock " + sanitize_display(path) + ": path is not a regular file"}
            end
            set al_current to read_lock(path)
            if al_current.ok is no and (al_current.kind is "empty" or al_current.kind is "partial") then
                set al_retry to read_lock_retry_until(path, 4, deadline)
                if al_retry.ok is yes then
                    set al_current to al_retry
                else if al_retry.kind is "empty" or al_retry.kind is "partial" then
                    if pending_lock_should_wait(path, pid, session) is yes then
                        give back {ok: no, acquired: no, stale: no, owner: nothing, message: "task store lock " + sanitize_display(path) + " is being published"}
                    end
                    set al_current to al_retry
                else
                    set al_current to al_retry
                end
            end
            if al_current.ok is yes then
                if lock_owner_stale(al_current.owner, root) is no then
                    give back {ok: no, acquired: no, stale: no, owner: al_current.owner, message: lock_owner_message(al_current.owner, path)}
                end
            end
            set al_reclaimed to reclaim_stale_lock(path, pid, session, root)
            if al_reclaimed.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: al_current.owner, message: al_reclaimed.message}
            end
            set al_stale to yes
            set al_attempt to al_attempt + 1
        end
        give back {ok: no, acquired: no, stale: al_stale, owner: nothing, message: "task store lock " + sanitize_display(path) + " is busy"}
    end
    to acquire_lock_wait(path, pid, session, root, timeout, poll)
        set alw_wait to numeric_or(timeout, 0)
        if alw_wait <= 0 then
            give back acquire_lock(path, pid, session, root)
        end
        if alw_wait > MAX_LOCK_WAIT then
            set alw_wait to MAX_LOCK_WAIT
        end
        set alw_interval to numeric_or(poll, 0.05)
        if alw_interval <= 0 then
            set alw_interval to 0.05
        end
        if alw_interval < MIN_LOCK_POLL then
            set alw_interval to MIN_LOCK_POLL
        end
        set alw_started to time_now_float()
        set alw_deadline to alw_started + alw_wait
        set alw_result to acquire_lock_until(path, pid, session, root, alw_deadline)
        set alw_last_message to ""
        while alw_result.acquired is no
            set alw_message_now to to_text(alw_result.message)
            if contains(alw_message_now, "deadline reached") is no then
                set alw_last_message to alw_message_now
            end
            if starts_with(alw_message_now, "cannot ") then
                give back alw_result
            end
            if starts_with(alw_message_now, "lock owner ") then
                give back alw_result
            end
            set alw_remaining to alw_deadline - time_now_float()
            if alw_remaining <= 0 then
                break
            end
            set alw_delay to alw_interval
            if alw_delay > alw_remaining then
                set alw_delay to alw_remaining
            end
            time.sleep(alw_delay)
            if time_now_float() >= alw_deadline then
                set alw_result to acquire_lock_until(path, pid, session, root, alw_deadline)
                break
            end
            set alw_result to acquire_lock_until(path, pid, session, root, alw_deadline)
        end
        if alw_result.acquired is no and alw_result.ok is no then
            set alw_elapsed to time_now_float() - alw_started
            set alw_elapsed_text to to_text(math.floor(alw_elapsed * 1000) / 1000)
            set alw_message to to_text(alw_result.message)
            if contains(alw_message, "deadline reached") then
                if alw_last_message is not "" then
                    set alw_message to alw_last_message
                else
                    set alw_message to "task store lock " + sanitize_display(path) + " is busy"
                end
            end
            set alw_result.message to alw_message + " (waited " + alw_elapsed_text + "s)"
        end
        give back alw_result
    end
    to release_lock_session(path, pid, session)
        if not is_text(path) then
            give back {ok: no, message: "no lock path given"}
        end
        if trim(path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        if valid_task_id(pid) is nothing then
            give back {ok: no, message: "lock release requires a valid owner pid"}
        end
        if valid_lock_session(session) is no then
            give back {ok: no, message: "lock release requires the exact session token"}
        end
        if path_is_special_device(path) is yes then
            give back {ok: no, message: "refusing to remove lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        set rel_info to path_preflight_target(path)
        if rel_info.ok is no then
            if rel_info.kind is "missing_parent" then
                give back {ok: yes, message: ""}
            end
            give back {ok: no, message: "refusing to remove lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        set rel_leaf to path_leaf_regular_status(rel_info)
        if rel_leaf.ok is no or (rel_leaf.exists is yes and rel_leaf.regular is no) then
            give back {ok: no, message: "refusing to remove lock " + sanitize_display(path) + ": path is not a regular file"}
        end
        if rel_leaf.exists is no then
            remove_pending_marker_exact(pid, session, path + ".pending")
            give back {ok: yes, message: ""}
        end
        set rel_current to read_lock(path)
        if rel_current.ok is no then
            if rel_current.kind is "missing" then
                give back {ok: yes, message: ""}
            end
            give back {ok: no, message: "cannot verify lock ownership during release: " + sanitize_display(rel_current.message)}
        end
        if rel_current.owner.pid is not pid then
            give back {ok: no, message: "lock is owned by pid " + to_text(rel_current.owner.pid)}
        end
        if rel_current.owner.session is not session then
            give back {ok: no, message: "lock is owned by another session"}
        end
        set rel_guard to path + ".reclaim"
        set rel_guard_result to guard_acquire(rel_guard, pid, session, "/proc")
        if rel_guard_result.ok is no then
            give back {ok: no, message: "cannot acquire release guard for " + sanitize_display(path) + ": " + rel_guard_result.message}
        end
        set rel_check to read_lock(path)
        if rel_check.ok is no then
            release_guard_file(rel_guard, pid, session)
            if rel_check.kind is "missing" then
                remove_pending_marker_exact(pid, session, path + ".pending")
                give back {ok: yes, message: ""}
            end
            give back {ok: no, message: "cannot verify lock ownership during release: " + sanitize_display(rel_check.message)}
        end
        if guard_owner_matches(rel_check.owner, pid, session) is no then
            release_guard_file(rel_guard, pid, session)
            if rel_check.owner.pid is not pid then
                give back {ok: no, message: "lock is owned by pid " + to_text(rel_check.owner.pid)}
            end
            give back {ok: no, message: "lock is owned by another session"}
        end
        set rel_tomb_name to unique_child_name(rel_info, ".release")
        if rel_tomb_name is "" then
            release_guard_file(rel_guard, pid, session)
            give back {ok: no, message: "cannot remove lock " + sanitize_display(path) + ": no unique temporary path available"}
        end
        set rel_renamed to anchored_rename_name(rel_info, rel_info.name, rel_tomb_name, no)
        if rel_renamed.ok is no then
            release_guard_file(rel_guard, pid, session)
            give back {ok: no, message: "cannot remove lock " + sanitize_display(path) + ": " + sanitize_display(rel_renamed.message)}
        end
        set rel_tomb_path to join_path_text(rel_info.parent, rel_tomb_name)
        set rel_detached to read_lock(rel_tomb_path)
        if rel_detached.ok is no then
            if path_lstat_safe(path) is nothing then
                anchored_rename_name(rel_info, rel_tomb_name, rel_info.name, no)
            end
            release_guard_file(rel_guard, pid, session)
            give back {ok: no, message: "cannot verify lock ownership during release"}
        end
        if guard_owner_matches(rel_detached.owner, pid, session) is no then
            if path_lstat_safe(path) is nothing then
                anchored_rename_name(rel_info, rel_tomb_name, rel_info.name, no)
            end
            release_guard_file(rel_guard, pid, session)
            give back {ok: no, message: "lock ownership changed during release"}
        end
        anchored_delete_named(rel_info, rel_tomb_name)
        release_guard_file(rel_guard, pid, session)
        remove_pending_marker_exact(pid, session, path + ".pending")
        give back {ok: yes, message: ""}
    end
    to release_lock(path, pid)
        if not is_text(path) or trim(path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        if valid_task_id(pid) is nothing then
            give back {ok: no, message: "lock release requires a valid owner pid"}
        end
        set rl2_current to read_lock(path)
        if rl2_current.ok is no then
            if rl2_current.kind is "missing" then
                give back {ok: yes, message: ""}
            end
            give back {ok: no, message: "cannot verify lock ownership during release: " + sanitize_display(rl2_current.message)}
        end
        if rl2_current.owner.pid is not pid then
            give back {ok: no, message: "lock is owned by pid " + to_text(rl2_current.owner.pid)}
        end
        give back release_lock_session(path, pid, rl2_current.owner.session)
    end
    to first_command(arguments)
        if length(arguments) is 0 then
            give back ""
        end
        give back lowercase(arguments[0])
    end
    to store_health(path)
        set sh_exists to files.exists(path)
        set sh_loaded to load_store(path)
        set sh_backup_path to default_backup_path(path)
        set sh_backup_exists to files.exists(sh_backup_path)
        set sh_backup_ok to no
        set sh_backup_tasks to 0
        set sh_backup_message to ""
        if sh_backup_exists is yes then
            set sh_backup to load_store(sh_backup_path)
            if sh_backup.ok is yes then
                set sh_backup_ok to yes
                set sh_backup_tasks to length(sh_backup.store.tasks)
            else
                set sh_backup_message to sh_backup.message
            end
        end
        give back {exists: sh_exists, ok: sh_loaded.ok, kind: sh_loaded.kind, message: sh_loaded.message, tasks: length(sh_loaded.store.tasks), next_id: sh_loaded.store.next_id, backup_path: sh_backup_path, backup_exists: sh_backup_exists, backup_ok: sh_backup_ok, backup_tasks: sh_backup_tasks, backup_message: sh_backup_message}
    end
    to check_store_command(chc_path, chc_arguments, chc_now, chc_options)
        set chc_rest to skip(chc_arguments, 1)
        if length(chc_rest) > 0 then
            give back command_error(empty_store(), "The check command takes no arguments.")
        end
        set chc_health to store_health(chc_path)
        set chc_warnings to []
        if chc_health.ok is no then
            set chc_message to chc_health.message
            if chc_health.backup_ok is yes then
                set chc_message to chc_message + " A valid backup is available at " + sanitize_display(chc_health.backup_path) + "; run 'restore' to recover it."
            else if chc_health.backup_exists is yes then
                set chc_warnings to push(chc_warnings, "Backup " + sanitize_display(chc_health.backup_path) + " is also unreadable: " + sanitize_display(chc_health.backup_message))
            end
            set chc_failure to command_error(empty_store(), chc_message)
            set chc_failure.warnings to chc_warnings
            if chc_options.json is yes then
                set chc_failure.output to safe_json(chc_health)
            end
            give back chc_failure
        end
        set chc_output to "No task store at " + sanitize_display(chc_path) + " yet."
        if chc_health.exists is yes then
            set chc_output to "Task store is healthy: " + to_text(chc_health.tasks) + " task(s), next id " + to_text(chc_health.next_id) + "."
        end
        if chc_health.backup_exists is yes then
            if chc_health.backup_ok is yes then
                set chc_output to chc_output + "\nBackup: " + sanitize_display(chc_health.backup_path) + " (" + to_text(chc_health.backup_tasks) + " task(s))."
            else
                set chc_output to chc_output + "\nBackup: " + sanitize_display(chc_health.backup_path) + " (unreadable)."
                set chc_warnings to push(chc_warnings, "Backup " + sanitize_display(chc_health.backup_path) + " is unreadable: " + sanitize_display(chc_health.backup_message))
            end
        else
            set chc_output to chc_output + "\nBackup: none."
        end
        if chc_options.json is yes then
            set chc_output to safe_json(chc_health)
        end
        set chc_result to command_success(empty_store(), chc_output, no)
        set chc_result.warnings to chc_warnings
        give back chc_result
    end
    to store_file_command(sfc_path, sfc_store, sfc_arguments, sfc_now, sfc_options)
        set sfc_command to first_command(sfc_arguments)
        if sfc_command is not "backup" and sfc_command is not "restore" then
            give back {handled: no, result: nothing}
        end
        set sfc_rest to skip(sfc_arguments, 1)
        set sfc_parsed to parse_file_command_args(sfc_rest)
        if sfc_parsed.ok is no then
            give back {handled: yes, result: command_error(sfc_store, sfc_parsed.message)}
        end
        if sfc_command is "backup" then
            set sfc_target to sfc_parsed.file
            if sfc_target is nothing then
                set sfc_target to default_backup_path(sfc_path)
            end
            set sfc_target_error to backup_target_path_error(sfc_target, sfc_path)
            if sfc_target_error is not "" then
                give back {handled: yes, result: command_error(sfc_store, sfc_target_error)}
            end
            if sfc_options.dry_run is yes then
                set sfc_output to "Would back up " + to_text(length(sfc_store.tasks)) + " task(s) to " + sanitize_display(sfc_target) + "."
                set sfc_result to command_success(sfc_store, sfc_output, no)
            else
                set sfc_saved to save_store_with_options(sfc_target, sfc_store, {no_backup: yes})
                if sfc_saved.ok is no then
                    give back {handled: yes, result: command_error(sfc_store, sfc_saved.message)}
                end
                set sfc_output to "Backed up " + to_text(length(sfc_store.tasks)) + " task(s) to " + sanitize_display(sfc_target) + "."
                set sfc_result to command_success(sfc_store, sfc_output, no)
            end
            if sfc_options.json is yes then
                set sfc_result.output to safe_json({path: sfc_target, count: length(sfc_store.tasks), dry_run: sfc_options.dry_run, store: sfc_store})
            end
            give back {handled: yes, result: sfc_result}
        end
        set sfc_source to sfc_parsed.file
        if sfc_source is nothing then
            set sfc_source to default_backup_path(sfc_path)
        end
        set sfc_source_error to restore_source_path_error(sfc_source, sfc_path)
        if sfc_source_error is not "" then
            give back {handled: yes, result: command_error(sfc_store, sfc_source_error)}
        end
        if files.exists(sfc_source) is no then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': file does not exist.")}
        end
        if path_is_directory(sfc_source) is yes then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': path is a directory.")}
        end
        if path_is_special_device(sfc_source) is yes then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': path is not a regular file.")}
        end
        set sfc_loaded to load_store(sfc_source)
        if sfc_loaded.ok is no then
            give back {handled: yes, result: command_error(sfc_store, "Cannot restore '" + sanitize_display(sfc_source) + "': " + sfc_loaded.message)}
        end
        set sfc_count to length(sfc_loaded.store.tasks)
        if sfc_options.dry_run is yes then
            set sfc_output to "Would restore " + to_text(sfc_count) + " task(s) from " + sanitize_display(sfc_source) + "."
        else
            set sfc_output to "Restored " + to_text(sfc_count) + " task(s) from " + sanitize_display(sfc_source) + "."
        end
        set sfc_result to command_success(sfc_loaded.store, sfc_output, yes)
        set sfc_result.no_backup to yes
        if sfc_options.json is yes then
            set sfc_result.output to safe_json({path: sfc_source, count: sfc_count, dry_run: sfc_options.dry_run, store: sfc_loaded.store})
        end
        give back {handled: yes, result: sfc_result}
    end
    to command_is_read_only(arguments, options)
        if options is not nothing then
            if options.dry_run is yes then
                give back yes
            end
        end
        if length(arguments) is 0 then
            give back yes
        end
        set cir_command to lowercase(arguments[0])
        if cir_command is "help" or cir_command is "--help" or cir_command is "-h" then
            give back yes
        end
        if cir_command is "version" or cir_command is "--version" or cir_command is "-V" then
            give back yes
        end
        if cir_command is "list" or cir_command is "ls" then
            give back yes
        end
        if cir_command is "search" or cir_command is "find" then
            give back yes
        end
        if cir_command is "show" or cir_command is "tags" or cir_command is "stats" then
            give back yes
        end
        if cir_command is "export" or cir_command is "backup" then
            give back yes
        end
        if cir_command is "check" or cir_command is "doctor" then
            give back yes
        end
        give back no
    end
    to run_command_locked(rcl_store_path, rcl_arguments, rcl_now, rcl_options)
        set rcl_command to first_command(rcl_arguments)
        if rcl_command is "check" or rcl_command is "doctor" then
            give back check_store_command(rcl_store_path, rcl_arguments, rcl_now, rcl_options)
        end
        set rcl_warnings to []
        set rcl_result to nothing
        if rcl_command is "restore" then
            set rcl_file to store_file_command(rcl_store_path, empty_store(), rcl_arguments, rcl_now, rcl_options)
            if rcl_file.handled is yes then
                set rcl_result to rcl_file.result
            else
                give back command_error(empty_store(), "Cannot process restore command.")
            end
        else
            set rcl_loaded to nothing
            if command_is_read_only(rcl_arguments, rcl_options) is yes then
                set rcl_raw_loaded to load_store(rcl_store_path)
                set rcl_loaded to {ok: rcl_raw_loaded.ok, store: rcl_raw_loaded.store, recovered: no, fresh: no, backup: "", message: rcl_raw_loaded.message}
            else
                set rcl_loaded to load_or_recover_store(rcl_store_path)
            end
            if rcl_loaded.ok is no then
                give back {ok: no, store: empty_store(), output: "", changed: no, warnings: rcl_warnings, message: rcl_loaded.message}
            end
            if rcl_loaded.recovered is yes then
                set rcl_warnings to push(rcl_warnings, rcl_loaded.message)
            end
            set rcl_file to store_file_command(rcl_store_path, rcl_loaded.store, rcl_arguments, rcl_now, rcl_options)
            if rcl_file.handled is yes then
                set rcl_result to rcl_file.result
            else
                set rcl_result to dispatch_with_options_at(rcl_loaded.store, rcl_arguments, rcl_now, rcl_options, rcl_store_path)
            end
        end
        if rcl_result.ok is yes and rcl_result.changed is yes and rcl_options.dry_run is not yes then
            set rcl_save_options to {no_backup: rcl_options.no_backup}
            if rcl_result.no_backup is yes then
                set rcl_save_options.no_backup to yes
            end
            set rcl_saved to save_store_with_options(rcl_store_path, rcl_result.store, rcl_save_options)
            if rcl_saved.ok is no then
                give back {ok: no, store: rcl_result.store, output: rcl_result.output, changed: yes, warnings: rcl_warnings, message: rcl_saved.message}
            end
        end
        set rcl_result.warnings to chain(rcl_warnings, rcl_result.warnings)
        give back rcl_result
    end
    to run_command_with_options(rcw_store_path, rcw_arguments, rcw_now, rcw_options)
        if not is_text(rcw_store_path) then
            give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: "no store path given"}
        end
        if trim(rcw_store_path) is "" then
            give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: "no store path given"}
        end
        set rcw_use_lock to rcw_options.lock
        set rcw_lock_path to default_lock_path(rcw_store_path)
        set rcw_pid to current_pid()
        set rcw_session to new_session(rcw_pid)
        if rcw_use_lock is yes then
            set rcw_acquired to acquire_lock_wait(rcw_lock_path, rcw_pid, rcw_session, "/proc", rcw_options.lock_timeout, rcw_options.lock_poll)
            if rcw_acquired.ok is no then
                give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: rcw_acquired.message}
            end
        end
        set rcw_result to run_command_locked(rcw_store_path, rcw_arguments, rcw_now, rcw_options)
        if rcw_use_lock is yes then
            set rcw_released to release_lock_session(rcw_lock_path, rcw_pid, rcw_session)
            if rcw_released.ok is no then
                set rcw_result.warnings to push(rcw_result.warnings, sanitize_display(rcw_released.message))
            end
        end
        give back rcw_result
    end
    to run_command(rc_store_path, rc_arguments, rc_now)
        set rc_parsed to parse_cli_options(rc_arguments)
        if rc_parsed.ok is no then
            give back {ok: no, store: empty_store(), output: "", changed: no, warnings: [], message: rc_parsed.message}
        end
        set rc_path to rc_store_path
        if rc_parsed.options.file is not nothing then
            set rc_path to rc_parsed.options.file
        end
        give back run_command_with_options(rc_path, rc_parsed.args, rc_now, rc_parsed.options)
    end
    to main_result(mn_arguments)
        set mn_parsed to parse_cli_options(mn_arguments)
        if mn_parsed.ok is no then
            console.error("Error: " + sanitize_display(mn_parsed.message))
            give back {ok: no, exit_code: 2, output: "", message: mn_parsed.message, result: nothing}
        end
        set mn_store_path to default_store_path()
        if mn_parsed.options.file is not nothing then
            set mn_store_path to mn_parsed.options.file
        end
        set mn_result to run_command_with_options(mn_store_path, mn_parsed.args, time.now().seconds, mn_parsed.options)
        if mn_result.ok is yes then
            if mn_result.output is not "" and mn_parsed.options.quiet is no then
                say sanitize_output(mn_result.output)
            end
            if mn_parsed.options.quiet is no then
                for each mn_warning in mn_result.warnings
                    console.error("Warning: " + sanitize_display(mn_warning))
                end
            end
            give back {ok: yes, exit_code: 0, output: mn_result.output, message: "", result: mn_result}
        end
        if mn_result.output is not "" and mn_parsed.options.quiet is no then
            say sanitize_output(mn_result.output)
        end
        set mn_error_message to ""
        if is_text(mn_result.message) then
            set mn_error_message to mn_result.message
        end
        if trim(mn_error_message) is not "" then
            console.error("Error: " + sanitize_display(mn_error_message))
        end
        if mn_parsed.options.quiet is no then
            for each mn_warning in mn_result.warnings
                console.error("Warning: " + sanitize_display(mn_warning))
            end
        end
        give back {ok: no, exit_code: 1, output: mn_result.output, message: mn_error_message, result: mn_result}
    end
    to main(mn_arguments)
        give back main_result(mn_arguments)
    end
    export all
end
set todo_cli_cli_result to TodoCli.main_result(sys.argv())
if todo_cli_cli_result.ok is not yes then
    sys.exit(todo_cli_cli_result.exit_code)
end
