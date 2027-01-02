module MarkdownHtml

    // Reentrant state lives in a closure captured by a module constant.
    // Every state transition is applied atomically inside one closure call;
    // no read-modify-write pair is split across helper calls.
    to hb_state_new()
        set hbst to {
            depth: 0,
            work_used: 0,
            work_limit: 0,
            rows_used: 0,
            rows_limit: 0,
            failed: no,
            error_code: "",
            truncated: no
        }
        give back to(op, a, b)
            if op is 1 then
                give back hbst.depth
            end
            if op is 2 then
                give back hbst.work_used
            end
            if op is 3 then
                give back hbst.work_limit
            end
            if op is 4 then
                give back hbst.rows_used
            end
            if op is 5 then
                give back hbst.rows_limit
            end
            if op is 6 then
                give back hbst.failed
            end
            if op is 7 then
                give back hbst.error_code
            end
            if op is 8 then
                give back hbst.truncated
            end
            if op is 9 then
                if hbst.depth <= 0 then
                    set hbst.depth to 0
                    set hbst.work_used to 0
                    set hbst.work_limit to MAX_HTML_WORK
                    set hbst.rows_used to 0
                    set hbst.rows_limit to MAX_HTML_TABLE_ROWS_TOTAL
                    set hbst.failed to no
                    set hbst.error_code to ""
                    set hbst.truncated to no
                    if is_number(a) is yes then
                        if a is a and a > 0 and a <= 9007199254740991 then
                            set hbst.work_limit to floor(a)
                        end
                    end
                    if is_number(b) is yes then
                        if b is b and b > 0 and b <= 9007199254740991 then
                            set hbst.rows_limit to floor(b)
                        end
                    end
                end
                set hbst.depth to hbst.depth + 1
                give back 0
            end
            if op is 10 then
                if hbst.depth > 0 then
                    set hbst.depth to hbst.depth - 1
                end
                if hbst.depth <= 0 then
                    set hbst.depth to 0
                    set hbst.work_used to 0
                    set hbst.work_limit to 0
                    set hbst.rows_used to 0
                    set hbst.rows_limit to 0
                    set hbst.failed to no
                    set hbst.error_code to ""
                    set hbst.truncated to no
                end
                give back 0
            end
            if op is 11 then
                if hbst.depth > 0 then
                    set hbst.failed to yes
                    if is_text(a) is yes and a is not "" and hbst.error_code is "" then
                        set hbst.error_code to a
                    end
                    if b is yes then
                        set hbst.truncated to yes
                    end
                end
                give back 0
            end
            if op is 12 then
                if hbst.depth <= 0 then
                    give back no
                end
                if hbst.failed is yes then
                    give back no
                end
                if is_number(a) is no then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.work_used to hbst.work_limit + 1
                    give back no
                end
                if a is not a or a < 1 or a > 9007199254740991 or a < -9007199254740991 or floor(a) is not a then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.work_used to hbst.work_limit + 1
                    give back no
                end
                set add to floor(a)
                if add < 1 or add > hbst.work_limit or hbst.work_used > hbst.work_limit - add then
                    set hbst.work_used to hbst.work_limit + 1
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    give back no
                end
                set hbst.work_used to hbst.work_used + add
                give back yes
            end
            if op is 13 then
                if hbst.depth <= 0 then
                    give back no
                end
                if hbst.failed is yes then
                    give back no
                end
                if is_number(a) is no then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.rows_used to hbst.rows_limit + 1
                    give back no
                end
                if a is not a or a < 1 or a > 9007199254740991 or a < -9007199254740991 or floor(a) is not a then
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    set hbst.rows_used to hbst.rows_limit + 1
                    give back no
                end
                set add to floor(a)
                if add < 1 or add > hbst.rows_limit or hbst.rows_used > hbst.rows_limit - add then
                    set hbst.rows_used to hbst.rows_limit + 1
                    set hbst.failed to yes
                    set hbst.truncated to yes
                    if hbst.error_code is "" then
                        set hbst.error_code to "truncated"
                    end
                    give back no
                end
                set hbst.rows_used to hbst.rows_used + add
                give back yes
            end
            give back 0
        end
    end

    constant HB_STATE to hb_state_new()

    to hb_state_depth_get()
        give back HB_STATE(1, 0, 0)
    end
    to hb_state_work_used_get()
        give back HB_STATE(2, 0, 0)
    end
    to hb_state_work_limit_get()
        give back HB_STATE(3, 0, 0)
    end
    to hb_state_rows_used_get()
        give back HB_STATE(4, 0, 0)
    end
    to hb_state_rows_limit_get()
        give back HB_STATE(5, 0, 0)
    end
    to hb_state_failed_get()
        give back HB_STATE(6, 0, 0)
    end
    to hb_state_error_code_get()
        give back HB_STATE(7, 0, 0)
    end
    to hb_state_truncated_get()
        give back HB_STATE(8, 0, 0)
    end


    constant MAX_HTML_BLOCKS to 50000
    constant MAX_HTML_ITEMS to 50000
    constant MAX_HTML_TABLE_ROWS to 100000
    constant MAX_HTML_TABLE_CELLS to 256
    constant MAX_HTML_TABLE_CELLS_TOTAL to 100000
    constant MAX_HTML_BLOCK_DEPTH to 32
    constant MAX_HTML_OUTPUT_BYTES to 16777216
    constant MAX_HTML_WORK to 2000000
    constant MAX_HTML_TABLE_ROWS_TOTAL to 300000
    constant MAX_TITLE_HEADINGS to 256
    constant MAX_TITLE_BYTES to 4096


    to html_begin(hb_work_arg, hb_rows_arg)
        HB_STATE(9, hb_work_arg, hb_rows_arg)
    end

    to html_end()
        HB_STATE(10, 0, 0)
    end

    to html_active()
        give back HB_STATE(1, 0, 0) > 0
    end

    to html_failed()
        give back HB_STATE(6, 0, 0)
    end

    to html_mark_failed_with(code, trunc)
        HB_STATE(11, code, trunc)
    end

    to html_mark_failed()
        MarkdownHtml.html_mark_failed_with("render_failed", no)
    end

    to html_mark_truncated()
        MarkdownHtml.html_mark_failed_with("truncated", yes)
    end

    to html_error_code()
        if HB_STATE(6, 0, 0) is no then
            give back ""
        end
        if HB_STATE(7, 0, 0) is "" then
            give back "render_failed"
        end
        give back HB_STATE(7, 0, 0)
    end

    to html_truncated()
        give back HB_STATE(8, 0, 0)
    end

    to html_charge(hc_cost)
        give back HB_STATE(12, hc_cost, 0)
    end

    to html_charge_rows(hr_count)
        give back HB_STATE(13, hr_count, 0)
    end

    to cap_items(ci_value, ci_limit)
        set ci_output to []
        if type_of(ci_value) is not "list" then
            give back ci_output
        end
        if is_number(ci_limit) is no then
            give back ci_output
        end
        if ci_limit is not ci_limit or ci_limit <= 0 then
            give back ci_output
        end
        if ci_limit > 100000 then
            set ci_limit to 100000
        end
        set ci_limit to floor(ci_limit)
        if length(ci_value) > ci_limit then
            MarkdownHtml.html_mark_truncated()
        end
        set ci_index to 0
        while ci_index < length(ci_value) and ci_index < ci_limit
            append("ci_output", ci_value[ci_index])
            set ci_index to ci_index + 1
        end
        give back ci_output
    end

    to field_text(ft_value)
        set ft_text to ""
        if is_text(ft_value) is yes then
            set ft_text to ft_value
        else if ft_value is nothing then
            give back ""
        else
            try
                set ft_text to to_text(ft_value)
            catch error
                give back ""
            end
        end
        // Valid UTF-8 bytes are never fewer than the character count, so an
        // oversized character count is rejected before any byte conversion.
        if length(ft_text) > MAX_HTML_OUTPUT_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        try
            if regex.is_match(ft_text, "[^\u0000-\u007f]") is no then
                if length(ft_text) > MAX_HTML_OUTPUT_BYTES then
                    MarkdownHtml.html_mark_truncated()
                    give back ""
                end
                give back ft_text
            end
        catch error
        end
        try
            set ft_encoded to bytes.from_text(ft_text)
            if bytes.text(ft_encoded) is not ft_text then
                give back ""
            end
            if length(ft_encoded) > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
        catch error
            give back ""
        end
        give back ft_text
    end

    to escape_bounded_text(ebt_value)
        import MarkdownInline
        if is_text(ebt_value) is no then
            give back ""
        end
        set ebt_bound to MarkdownInline.escaped_byte_upper_bound(ebt_value)
        if ebt_bound > MAX_HTML_OUTPUT_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        give back MarkdownInline.escape_html(ebt_value)
    end

    to escaped_field_html(efh_value)
        set efh_text to MarkdownHtml.field_text(efh_value)
        give back MarkdownHtml.escape_bounded_text(efh_text)
    end

    to text_byte_size(tb_value)
        if is_text(tb_value) is no then
            give back MAX_HTML_OUTPUT_BYTES + 1
        end
        if length(tb_value) > MAX_HTML_OUTPUT_BYTES then
            give back MAX_HTML_OUTPUT_BYTES + 1
        end
        try
            if regex.is_match(tb_value, "[^\u0000-\u007f]") is no then
                give back length(tb_value)
            end
        catch error
        end
        try
            set tb_encoded to bytes.from_text(tb_value)
            if bytes.text(tb_encoded) is not tb_value then
                give back MAX_HTML_OUTPUT_BYTES + 1
            end
            give back length(tb_encoded)
        catch error
            give back MAX_HTML_OUTPUT_BYTES + 1
        end
    end

    to alignment_attr(aa_value)
        set aa_text to MarkdownHtml.field_text(aa_value)
        if aa_text is "left" or aa_text is "center" or aa_text is "right" then
            give back " style=\"text-align:" + aa_text + "\""
        end
        give back ""
    end

    to safe_render(sr_nodes)
        import MarkdownInline
        set sr_outer to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MarkdownInline.render_default_limit())
            set sr_outer to yes
        end
        try
            set sr_output to MarkdownInline.render(sr_nodes)
            if MarkdownInline.render_failed() is yes then
                MarkdownHtml.html_mark_failed()
            end
            give back sr_output
        catch error
            MarkdownHtml.html_mark_failed()
            give back ""
        finally
            if sr_outer is yes then
                MarkdownInline.render_end()
            end
        end
    end

    to render_block(f0_block)
        import MarkdownInline
        set fb_outer_html to no
        if MarkdownHtml.html_active() is no then
            MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
            set fb_outer_html to yes
        end
        set fb_outer_inline to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MarkdownInline.render_default_limit())
            set fb_outer_inline to yes
        end
        try
            give back MarkdownHtml.render_block_checked(f0_block)
        finally
            if fb_outer_inline is yes then
                MarkdownInline.render_end()
            end
            if fb_outer_html is yes then
                MarkdownHtml.html_end()
            end
        end
    end

    to known_block_type(kb_type)
        if kb_type is "heading" or kb_type is "paragraph" or kb_type is "code" or kb_type is "blockquote" or kb_type is "list" or kb_type is "table" or kb_type is "hr" then
            give back yes
        end
        give back no
    end

    to render_block_checked(f0_block)
        import MarkdownInline
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.render_block_checked_inner(f0_block)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set f0_outer_result to ""
        try
            set f0_outer_result to MarkdownHtml.render_block_checked_inner(f0_block)
        finally
            MarkdownHtml.html_end()
        end
        give back f0_outer_result
    end

    to render_block_checked_inner(f0_block)
        import MarkdownInline
        try
            set f0_output to MarkdownHtml.render_block_inner(f0_block)
            if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                give back ""
            end
            if is_text(f0_output) is no then
                MarkdownHtml.html_mark_failed_with("invalid_output", no)
                give back ""
            end
            if MarkdownHtml.text_byte_size(f0_output) > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            give back f0_output
        catch error
            MarkdownHtml.html_mark_failed_with("render_failed", no)
            give back ""
        end
    end

    to render_block_inner(f0_block)
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.render_block_inner_active(f0_block)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set f0_outer_result to ""
        try
            set f0_outer_result to MarkdownHtml.render_block_inner_active(f0_block)
        finally
            MarkdownHtml.html_end()
        end
        give back f0_outer_result
    end

    to block_children(bch_block)
        if is_record(bch_block) is no then
            give back []
        end
        set bch_children to bch_block.children
        if type_of(bch_children) is not "list" then
            set bch_children to bch_block.blocks
        end
        if type_of(bch_children) is "list" then
            give back bch_children
        end
        give back []
    end

    to render_block_leaf(rbl_block)
        import MarkdownInline
        import MarkdownParser
        if rbl_block is nothing or is_record(rbl_block) is no then
            MarkdownHtml.html_mark_failed_with("invalid_block", no)
            give back ""
        end
        if rbl_block.type is "heading" then
            set rbl_level to 1
            if is_number(rbl_block.level) is yes then
                if rbl_block.level is rbl_block.level then
                    if rbl_block.level >= 1 and rbl_block.level <= 6 then
                        set rbl_level to floor(rbl_block.level)
                    end
                end
            end
            set rbl_tag to "h" + to_text(rbl_level)
            set rbl_slug to MarkdownHtml.escaped_field_html(rbl_block.slug)
            if rbl_slug is "" then
                // Never emit an empty id. A missing/escaped-away slug fails
                // closed unless escaping already marked the render truncated.
                if MarkdownHtml.html_failed() is no and MarkdownHtml.html_truncated() is no then
                    MarkdownHtml.html_mark_failed_with("invalid_block", no)
                end
                give back ""
            end
            give back "<" + rbl_tag + " id=\"" + rbl_slug + "\">" + MarkdownHtml.safe_render(rbl_block.inlines) + "</" + rbl_tag + ">"
        end
        if rbl_block.type is "paragraph" then
            give back "<p>" + MarkdownHtml.safe_render(rbl_block.inlines) + "</p>"
        end
        if rbl_block.type is "code" then
            set rbl_class_attr to ""
            set rbl_language to MarkdownHtml.field_text(rbl_block.language)
            if rbl_language is not "" then
                set rbl_language_html to MarkdownHtml.escape_bounded_text(rbl_language)
                set rbl_class_attr to " class=\"language-" + rbl_language_html + "\""
            end
            set rbl_code_text to MarkdownHtml.field_text(rbl_block.text)
            set rbl_code_html to MarkdownHtml.escape_bounded_text(rbl_code_text)
            give back "<pre><code" + rbl_class_attr + ">" + rbl_code_html + "</code></pre>"
        end
        if rbl_block.type is "table" then
            set rbl_header_len to 0
            if type_of(rbl_block.header) is "list" then
                set rbl_header_len to length(rbl_block.header)
            end
            set rbl_row_count to 0
            if type_of(rbl_block.rows) is "list" then
                set rbl_row_count to length(rbl_block.rows)
            end
            if rbl_header_len > MAX_HTML_TABLE_CELLS or rbl_row_count > MAX_HTML_TABLE_ROWS then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            if rbl_row_count > 0 then
                if MarkdownHtml.html_charge(rbl_row_count) is no then
                    give back ""
                end
            end
            set rbl_table_cols to -1
            if type_of(rbl_block.header) is "list" then
                set rbl_table_cols to rbl_header_len
            end
            set rbl_total_cells to rbl_header_len
            if type_of(rbl_block.rows) is "list" then
                for each rbl_pre_row in rbl_block.rows
                    set rbl_row_len to 0
                    if type_of(rbl_pre_row) is "list" then
                        if rbl_table_cols >= 0 then
                            set rbl_row_len to rbl_table_cols
                        else
                            set rbl_row_len to length(rbl_pre_row)
                        end
                    end
                    if rbl_row_len > MAX_HTML_TABLE_CELLS then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    if rbl_total_cells + rbl_row_len > MAX_HTML_TABLE_CELLS_TOTAL then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    set rbl_total_cells to rbl_total_cells + rbl_row_len
                end
            end
            if rbl_total_cells > 0 then
                if MarkdownHtml.html_charge(rbl_total_cells) is no then
                    give back ""
                end
            end
            if rbl_row_count > 0 then
                if MarkdownHtml.html_charge_rows(rbl_row_count) is no then
                    give back ""
                end
            end
            set rbl_aligns to []
            if type_of(rbl_block.aligns) is "list" then
                if length(rbl_block.aligns) > MAX_HTML_TABLE_CELLS then
                    MarkdownHtml.html_mark_truncated()
                    give back ""
                end
                set rbl_aligns to MarkdownHtml.cap_items(rbl_block.aligns, MAX_HTML_TABLE_CELLS)
            end
            set rbl_header_parts to []
            set rbl_col to 0
            set rbl_table_len to 64
            if type_of(rbl_block.header) is "list" then
                for each rbl_cell in rbl_block.header
                    set rbl_align_html to ""
                    if rbl_col < length(rbl_aligns) then
                        set rbl_align_html to MarkdownHtml.alignment_attr(rbl_aligns[rbl_col])
                    end
                    set rbl_cell_html to "<th" + rbl_align_html + ">" + MarkdownHtml.safe_render(rbl_cell) + "</th>"
                    set rbl_table_len to rbl_table_len + MarkdownHtml.text_byte_size(rbl_cell_html)
                    if rbl_table_len > MAX_HTML_OUTPUT_BYTES then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    append("rbl_header_parts", rbl_cell_html)
                    set rbl_col to rbl_col + 1
                end
            end
            set rbl_body_parts to []
            if type_of(rbl_block.rows) is "list" then
                for each rbl_row in rbl_block.rows
                    set rbl_row_parts to []
                    set rbl_col to 0
                    if type_of(rbl_row) is "list" then
                        set rbl_row_len to length(rbl_row)
                        if rbl_table_cols >= 0 then
                            set rbl_row_len to rbl_table_cols
                        end
                        while rbl_col < rbl_row_len
                            set rbl_cell to nothing
                            if rbl_col < length(rbl_row) then
                                set rbl_cell to rbl_row[rbl_col]
                            end
                            set rbl_align_html to ""
                            if rbl_col < length(rbl_aligns) then
                                set rbl_align_html to MarkdownHtml.alignment_attr(rbl_aligns[rbl_col])
                            end
                            set rbl_cell_html to "<td" + rbl_align_html + ">" + MarkdownHtml.safe_render(rbl_cell) + "</td>"
                            set rbl_table_len to rbl_table_len + MarkdownHtml.text_byte_size(rbl_cell_html)
                            if rbl_table_len > MAX_HTML_OUTPUT_BYTES then
                                MarkdownHtml.html_mark_truncated()
                                give back ""
                            end
                            append("rbl_row_parts", rbl_cell_html)
                            set rbl_col to rbl_col + 1
                        end
                    end
                    set rbl_row_html to "<tr>" + join(rbl_row_parts, "") + "</tr>"
                    set rbl_table_len to rbl_table_len + MarkdownHtml.text_byte_size(rbl_row_html)
                    if rbl_table_len > MAX_HTML_OUTPUT_BYTES then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    append("rbl_body_parts", rbl_row_html)
                end
            end
            set rbl_table_html to "<table><thead><tr>" + join(rbl_header_parts, "") + "</tr></thead><tbody>" + join(rbl_body_parts, "") + "</tbody></table>"
            if MarkdownHtml.text_byte_size(rbl_table_html) > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            give back rbl_table_html
        end
        if rbl_block.type is "hr" then
            give back "<hr>"
        end
        MarkdownHtml.html_mark_failed_with("unknown_block", no)
        give back ""
    end

    to render_block_inner_active(rbt_block)
        import MarkdownInline
        if rbt_block is nothing or is_record(rbt_block) is no then
            MarkdownHtml.html_mark_failed_with("invalid_block", no)
            give back ""
        end
        set rbt_tasks to collections.push_right(collections.deque(), {kind: "block", block: rbt_block, depth: 0, unwrap: no})
        set rbt_parts to []
        set rbt_len to 0
        while length(rbt_tasks) > 0
            set rbt_pop to collections.pop_right(rbt_tasks)
            set rbt_tasks to rbt_pop.deque
            set rbt_task to rbt_pop.value
            set rbt_piece to ""
            if rbt_task.kind is "text" then
                set rbt_piece to rbt_task.text
            else if rbt_task.kind is "blocks" then
                set rbt_blocks to rbt_task.blocks
                set rbt_idx to rbt_task.index
                if rbt_idx < length(rbt_blocks) then
                    if rbt_idx >= MAX_HTML_BLOCKS then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    if rbt_task.depth > MAX_HTML_BLOCK_DEPTH then
                        MarkdownHtml.html_mark_truncated()
                        give back ""
                    end
                    if rbt_task.depth > 0 then
                        if MarkdownHtml.html_charge(1) is no then
                            give back ""
                        end
                    end
                    set rbt_next_blocks to rbt_task
                    set rbt_next_blocks.index to rbt_idx + 1
                    set rbt_tasks to collections.push_right(rbt_tasks, rbt_next_blocks)
                    set rbt_unwrapped to no
                    if rbt_task.unwrap_first is yes and rbt_idx is 0 then
                        set rbt_unwrapped to yes
                    end
                    set rbt_tasks to collections.push_right(rbt_tasks, {kind: "block", block: rbt_blocks[rbt_idx], depth: rbt_task.depth, unwrap: rbt_unwrapped})
                end
            else if rbt_task.kind is "items" then
                set rbt_items to rbt_task.items
                set rbt_idx to rbt_task.index
                if rbt_idx < length(rbt_items) then
                    set rbt_next_items to rbt_task
                    set rbt_next_items.index to rbt_idx + 1
                    set rbt_tasks to collections.push_right(rbt_tasks, rbt_next_items)
                    if is_record(rbt_items[rbt_idx]) is yes then
                        set rbt_tasks to collections.push_right(rbt_tasks, {kind: "list_item", item: rbt_items[rbt_idx], depth: rbt_task.depth})
                    end
                end
            else if rbt_task.kind is "list_item" then
                set rbt_item to rbt_task.item
                set rbt_item_children to MarkdownHtml.block_children(rbt_item)
                if length(rbt_item_children) > 0 then
                    set rbt_piece to "<li>"
                    set rbt_tasks to collections.push_right(rbt_tasks, {kind: "text", text: "</li>"})
                    set rbt_tasks to collections.push_right(rbt_tasks, {kind: "blocks", blocks: rbt_item_children, index: 0, depth: rbt_task.depth + 1, unwrap_first: yes})
                else
                    set rbt_item_inlines to nothing
                    try
                        set rbt_item_inlines to rbt_item.inlines
                    catch error
                        set rbt_item_inlines to nothing
                    end
                    set rbt_item_inner to MarkdownHtml.safe_render(rbt_item_inlines)
                    if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                        give back ""
                    end
                    set rbt_piece to "<li>" + rbt_item_inner + "</li>"
                end
            else if rbt_task.kind is "block" then
                set rbt_block to rbt_task.block
                if rbt_block is nothing or is_record(rbt_block) is no then
                    MarkdownHtml.html_mark_failed_with("invalid_block", no)
                    give back ""
                end
                if MarkdownHtml.known_block_type(rbt_block.type) is no then
                    MarkdownHtml.html_mark_failed_with("unknown_block", no)
                    give back ""
                end
                set rbt_type to rbt_block.type
                if rbt_type is "blockquote" then
                    set rbt_quote_children to MarkdownHtml.block_children(rbt_block)
                    if length(rbt_quote_children) > 0 then
                        set rbt_piece to "<blockquote>"
                        set rbt_tasks to collections.push_right(rbt_tasks, {kind: "text", text: "</blockquote>"})
                        set rbt_tasks to collections.push_right(rbt_tasks, {kind: "blocks", blocks: rbt_quote_children, index: 0, depth: rbt_task.depth + 1, unwrap_first: no})
                    else
                        set rbt_quote_inner to MarkdownHtml.safe_render(rbt_block.inlines)
                        if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                            give back ""
                        end
                        set rbt_piece to "<blockquote><p>" + rbt_quote_inner + "</p></blockquote>"
                    end
                else if rbt_type is "list" then
                    set rbt_tag to "ul"
                    set rbt_start_attr to ""
                    if rbt_block.ordered is yes then
                        set rbt_tag to "ol"
                        if is_number(rbt_block.start) is yes then
                            if rbt_block.start is rbt_block.start and rbt_block.start >= -9007199254740991 and rbt_block.start <= 9007199254740991 then
                                set rbt_start_value to floor(rbt_block.start)
                                if rbt_start_value is not 1 then
                                    set rbt_start_attr to " start=\"" + MarkdownInline.escape_html(to_text(rbt_start_value)) + "\""
                                end
                            end
                        end
                    end
                    set rbt_list_items to []
                    if type_of(rbt_block.items) is "list" then
                        set rbt_items_len to length(rbt_block.items)
                        if rbt_items_len > MAX_HTML_ITEMS then
                            MarkdownHtml.html_mark_truncated()
                            give back ""
                        end
                        if rbt_items_len > 0 then
                            if MarkdownHtml.html_charge(rbt_items_len) is no then
                                give back ""
                            end
                        end
                        set rbt_inline_limit to MarkdownInline.render_default_limit()
                        if MarkdownHtml.block_inline_node_count(rbt_block, rbt_inline_limit) > rbt_inline_limit then
                            MarkdownHtml.html_mark_truncated()
                            give back ""
                        end
                        set rbt_list_items to MarkdownHtml.cap_items(rbt_block.items, MAX_HTML_ITEMS)
                    end
                    set rbt_piece to "<" + rbt_tag + rbt_start_attr + ">"
                    set rbt_tasks to collections.push_right(rbt_tasks, {kind: "text", text: "</" + rbt_tag + ">"})
                    if length(rbt_list_items) > 0 then
                        set rbt_tasks to collections.push_right(rbt_tasks, {kind: "items", items: rbt_list_items, index: 0, depth: rbt_task.depth})
                    end
                else if rbt_task.unwrap is yes and rbt_type is "paragraph" then
                    set rbt_piece to MarkdownHtml.safe_render(rbt_block.inlines)
                    if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                        give back ""
                    end
                else
                    set rbt_piece to MarkdownHtml.render_block_leaf(rbt_block)
                    if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                        give back ""
                    end
                    if rbt_piece is "" and rbt_task.unwrap is no then
                        MarkdownHtml.html_mark_failed_with("render_failed", no)
                        give back ""
                    end
                end
            end
            if rbt_piece is not "" then
                set rbt_bytes to MarkdownHtml.text_byte_size(rbt_piece)
                if rbt_len > MAX_HTML_OUTPUT_BYTES - rbt_bytes then
                    MarkdownHtml.html_mark_truncated()
                    give back ""
                end
                set rbt_len to rbt_len + rbt_bytes
                append("rbt_parts", rbt_piece)
            end
        end
        give back join(rbt_parts, "")
    end

    to block_inline_node_count(bic_block, bic_remaining)
        if MarkdownHtml.html_active() is no then
            MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
            set bic_outer_result to 0
            try
                set bic_outer_result to MarkdownHtml.block_inline_node_count_iter(bic_block, bic_remaining)
            finally
                MarkdownHtml.html_end()
            end
            give back bic_outer_result
        end
        give back MarkdownHtml.block_inline_node_count_iter(bic_block, bic_remaining)
    end

    to block_inline_node_count_iter(bici_block, bici_remaining)
        if bici_block is nothing or is_record(bici_block) is no then
            give back 0
        end
        if is_number(bici_remaining) is no then
            give back 0
        end
        if bici_remaining is not bici_remaining or bici_remaining < 0 then
            give back 0
        end
        if bici_remaining > 9007199254740991 then
            set bici_remaining to 9007199254740991
        end
        set bici_limit to floor(bici_remaining)
        set bici_total to 0
        set bici_tasks to collections.push_right(collections.deque(), {kind: "block", block: bici_block, depth: 0})
        while length(bici_tasks) > 0
            set bici_pop to collections.pop_right(bici_tasks)
            set bici_tasks to bici_pop.deque
            set bici_task to bici_pop.value
            if bici_task.kind is "blocks" then
                if bici_task.index < length(bici_task.blocks) then
                    if bici_task.index >= MAX_HTML_BLOCKS then
                        give back bici_limit + 1
                    end
                    if bici_task.depth > MAX_HTML_BLOCK_DEPTH then
                        give back bici_limit + 1
                    end
                    if MarkdownHtml.html_charge(1) is no then
                        give back bici_limit + 1
                    end
                    set bici_next to bici_task
                    set bici_next.index to bici_task.index + 1
                    set bici_tasks to collections.push_right(bici_tasks, bici_next)
                    set bici_tasks to collections.push_right(bici_tasks, {kind: "block", block: bici_task.blocks[bici_task.index], depth: bici_task.depth})
                end
            else if bici_task.kind is "items" then
                if bici_task.index < bici_task.limit then
                    set bici_next to bici_task
                    set bici_next.index to bici_task.index + 1
                    set bici_tasks to collections.push_right(bici_tasks, bici_next)
                    set bici_item to bici_task.items[bici_task.index]
                    if is_record(bici_item) is yes then
                        set bici_children to MarkdownHtml.block_children(bici_item)
                        if length(bici_children) > 0 then
                            if length(bici_children) > MAX_HTML_BLOCKS then
                                give back bici_limit + 1
                            end
                            set bici_tasks to collections.push_right(bici_tasks, {kind: "blocks", blocks: bici_children, index: 0, depth: bici_task.depth + 1})
                        else if type_of(bici_item.inlines) is "list" then
                            set bici_len to length(bici_item.inlines)
                            if bici_len > bici_limit - bici_total then
                                give back bici_limit + 1
                            end
                            set bici_total to bici_total + bici_len
                        end
                    end
                end
            else if bici_task.kind is "block" then
                if bici_task.depth > MAX_HTML_BLOCK_DEPTH then
                    give back bici_limit + 1
                end
                set bici_blk to bici_task.block
                if is_record(bici_blk) is no then
                    set bici_type to ""
                else
                    set bici_type to ""
                    if is_text(bici_blk.type) is yes then
                        set bici_type to bici_blk.type
                    end
                end
                if bici_type is "heading" or bici_type is "paragraph" then
                    if type_of(bici_blk.inlines) is "list" then
                        set bici_len to length(bici_blk.inlines)
                        if bici_len > bici_limit - bici_total then
                            give back bici_limit + 1
                        end
                        set bici_total to bici_total + bici_len
                    end
                else if bici_type is "blockquote" then
                    set bici_children to MarkdownHtml.block_children(bici_blk)
                    if length(bici_children) > 0 then
                        if length(bici_children) > MAX_HTML_BLOCKS then
                            give back bici_limit + 1
                        end
                        set bici_tasks to collections.push_right(bici_tasks, {kind: "blocks", blocks: bici_children, index: 0, depth: bici_task.depth + 1})
                    else if type_of(bici_blk.inlines) is "list" then
                        set bici_len to length(bici_blk.inlines)
                        if bici_len > bici_limit - bici_total then
                            give back bici_limit + 1
                        end
                        set bici_total to bici_total + bici_len
                    end
                else if bici_type is "list" then
                    if type_of(bici_blk.items) is "list" then
                        set bici_items_len to length(bici_blk.items)
                        if bici_items_len > MAX_HTML_ITEMS then
                            set bici_items_len to MAX_HTML_ITEMS
                        end
                        if bici_items_len > 0 then
                            set bici_charge to bici_items_len * 4
                            if bici_charge > bici_limit or bici_charge < 1 then
                                set bici_charge to bici_limit + 1
                            end
                            if MarkdownHtml.html_charge(bici_charge) is no then
                                give back bici_limit + 1
                            end
                        end
                        set bici_item_i to 0
                        while bici_item_i < bici_items_len
                            set bici_item to bici_blk.items[bici_item_i]
                            if is_record(bici_item) is yes then
                                set bici_children to bici_item.children
                                if type_of(bici_children) is not "list" then
                                    set bici_children to bici_item.blocks
                                end
                                if type_of(bici_children) is "list" then
                                    if length(bici_children) > 0 then
                                        if length(bici_children) > MAX_HTML_BLOCKS then
                                            give back bici_limit + 1
                                        end
                                        set bici_tasks to collections.push_right(bici_tasks, {kind: "blocks", blocks: bici_children, index: 0, depth: bici_task.depth + 1})
                                    else
                                        set bici_item_inlines to bici_item.inlines
                                        if type_of(bici_item_inlines) is "list" then
                                            set bici_len to length(bici_item_inlines)
                                            if bici_len > bici_limit - bici_total then
                                                give back bici_limit + 1
                                            end
                                            set bici_total to bici_total + bici_len
                                        end
                                    end
                                else
                                    set bici_item_inlines to bici_item.inlines
                                    if type_of(bici_item_inlines) is "list" then
                                        set bici_len to length(bici_item_inlines)
                                        if bici_len > bici_limit - bici_total then
                                            give back bici_limit + 1
                                        end
                                        set bici_total to bici_total + bici_len
                                    end
                                end
                            end
                            set bici_item_i to bici_item_i + 1
                        end
                    end
                end
            end
        end
        give back bici_total
    end

    to block_table_cells(btc_block, btc_limit)
        if is_number(btc_limit) is no then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        if btc_limit is not btc_limit then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        if btc_limit < 0 or btc_limit > 9007199254740991 then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        if floor(btc_limit) is not btc_limit then
            give back MAX_HTML_TABLE_CELLS_TOTAL + 1
        end
        set btc_limit to floor(btc_limit)
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.block_table_cells_inner(btc_block, btc_limit)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set btc_outer_result to 0
        try
            set btc_outer_result to MarkdownHtml.block_table_cells_inner(btc_block, btc_limit)
        finally
            MarkdownHtml.html_end()
        end
        give back btc_outer_result
    end

    to block_table_cells_inner(btc_block, btc_limit)
        if is_number(btc_limit) is no then
            give back 0
        end
        if btc_limit is not btc_limit then
            give back 0
        end
        if btc_block is nothing or is_record(btc_block) is no then
            give back 0
        end
        if type_of(btc_block.type) is not "text" then
            give back 0
        end
        set btci_limit to btc_limit
        if btci_limit > 9007199254740991 then
            set btci_limit to 9007199254740991
        end
        set btci_total to 0
        set btci_tasks to collections.push_right(collections.deque(), {kind: "block", block: btc_block, depth: 0})
        while length(btci_tasks) > 0
            set btci_pop to collections.pop_right(btci_tasks)
            set btci_tasks to btci_pop.deque
            set btci_task to btci_pop.value
            if btci_task.kind is "blocks" then
                if btci_task.index < length(btci_task.blocks) then
                    if btci_task.index >= MAX_HTML_BLOCKS then
                        if btci_limit < 0 then
                            give back 0
                        end
                        give back btci_limit + 1
                    end
                    if btci_task.depth > MAX_HTML_BLOCK_DEPTH then
                        if btci_limit < 0 then
                            give back 0
                        end
                        give back btci_limit + 1
                    end
                    if MarkdownHtml.html_charge(1) is no then
                        if btci_limit < 0 then
                            give back 0
                        end
                        give back btci_limit + 1
                    end
                    set btci_next to btci_task
                    set btci_next.index to btci_task.index + 1
                    set btci_tasks to collections.push_right(btci_tasks, btci_next)
                    set btci_tasks to collections.push_right(btci_tasks, {kind: "block", block: btci_task.blocks[btci_task.index], depth: btci_task.depth})
                end
            else if btci_task.kind is "items" then
                if btci_task.index < btci_task.limit then
                    set btci_next to btci_task
                    set btci_next.index to btci_task.index + 1
                    set btci_tasks to collections.push_right(btci_tasks, btci_next)
                    set btci_item to btci_task.items[btci_task.index]
                    if is_record(btci_item) is yes then
                        set btci_children to MarkdownHtml.block_children(btci_item)
                        if length(btci_children) > 0 then
                            if length(btci_children) > MAX_HTML_BLOCKS then
                                if btci_limit < 0 then
                                    give back 0
                                end
                                give back btci_limit + 1
                            end
                            set btci_tasks to collections.push_right(btci_tasks, {kind: "blocks", blocks: btci_children, index: 0, depth: btci_task.depth + 1})
                        end
                    end
                end
            else if btci_task.kind is "block" then
                set btci_blk to btci_task.block
                if btci_task.depth > MAX_HTML_BLOCK_DEPTH then
                    if btci_limit < 0 then
                        give back 0
                    end
                    give back btci_limit + 1
                end
                if is_record(btci_blk) is no then
                    set btci_type to ""
                else
                    set btci_type to ""
                    if is_text(btci_blk.type) is yes then
                        set btci_type to btci_blk.type
                    end
                end
                if btci_type is "table" then
                    set btci_cols to -1
                    if type_of(btci_blk.header) is "list" then
                        set btci_cols to length(btci_blk.header)
                        if btci_total + btci_cols > btci_limit then
                            give back btci_limit + 1
                        end
                        set btci_total to btci_total + btci_cols
                    end
                    if type_of(btci_blk.rows) is "list" then
                        set btci_rows_len to length(btci_blk.rows)
                        if btci_rows_len > MAX_HTML_TABLE_ROWS then
                            if btci_limit < 0 then
                                give back 0
                            end
                            give back btci_limit + 1
                        end
                        if btci_rows_len > 0 then
                            if MarkdownHtml.html_charge(btci_rows_len) is no then
                                if btci_limit < 0 then
                                    give back 0
                                end
                                give back btci_limit + 1
                            end
                        end
                        for each btci_row in btci_blk.rows
                            set btci_row_len to 0
                            if type_of(btci_row) is "list" then
                                if btci_cols >= 0 then
                                    set btci_row_len to btci_cols
                                else
                                    set btci_row_len to length(btci_row)
                                end
                            end
                            if btci_total + btci_row_len > btci_limit then
                                give back btci_limit + 1
                            end
                            set btci_total to btci_total + btci_row_len
                        end
                    end
                else if btci_type is "blockquote" then
                    set btci_children to MarkdownHtml.block_children(btci_blk)
                    if length(btci_children) > 0 then
                        if length(btci_children) > MAX_HTML_BLOCKS then
                            if btci_limit < 0 then
                                give back 0
                            end
                            give back btci_limit + 1
                        end
                        set btci_tasks to collections.push_right(btci_tasks, {kind: "blocks", blocks: btci_children, index: 0, depth: btci_task.depth + 1})
                    end
                else if btci_type is "list" then
                    if type_of(btci_blk.items) is "list" then
                        set btci_items_len to length(btci_blk.items)
                        if btci_items_len > MAX_HTML_ITEMS then
                            set btci_items_len to MAX_HTML_ITEMS
                        end
                        set btci_item_i to 0
                        while btci_item_i < btci_items_len
                            set btci_item to btci_blk.items[btci_item_i]
                            if is_record(btci_item) is yes then
                                set btci_children to btci_item.children
                                if type_of(btci_children) is not "list" then
                                    set btci_children to btci_item.blocks
                                end
                                if type_of(btci_children) is "list" then
                                    if length(btci_children) > 0 then
                                        if length(btci_children) > MAX_HTML_BLOCKS then
                                            if btci_limit < 0 then
                                                give back 0
                                            end
                                            give back btci_limit + 1
                                        end
                                        set btci_tasks to collections.push_right(btci_tasks, {kind: "blocks", blocks: btci_children, index: 0, depth: btci_task.depth + 1})
                                    end
                                end
                            end
                            set btci_item_i to btci_item_i + 1
                        end
                    end
                end
            end
        end
        if btci_total > btci_limit then
            give back btci_limit + 1
        end
        give back btci_total
    end

    to render_fragment_result(f1_value)
        import MarkdownInline
        import MarkdownParser
        set fr_document to f1_value
        if is_text(f1_value) is yes then
            set fr_parsed to nothing
            set fr_parse_failed to no
            try
                set fr_parsed to MarkdownParser.parse(f1_value)
            catch error
                set fr_parse_failed to yes
            end
            if fr_parse_failed is yes or is_record(fr_parsed) is no then
                give back {ok: no, html: "", error: "cannot render invalid markdown", error_code: "invalid_document", truncated: no}
            end
            if fr_parsed.ok is no then
                set fr_code to "invalid_document"
                if is_text(fr_parsed.code) is yes and fr_parsed.code is not "" then
                    set fr_code to fr_parsed.code
                end
                give back {ok: no, html: "", error: "cannot render invalid markdown", error_code: fr_code, truncated: no}
            end
            set fr_document to fr_parsed
        else if is_record(f1_value) is yes then
            if f1_value.ok is no then
                set fr_code to "invalid_document"
                if is_text(f1_value.code) is yes and f1_value.code is not "" then
                    set fr_code to f1_value.code
                end
                give back {ok: no, html: "", error: "cannot render invalid document", error_code: fr_code, truncated: no}
            end
        end
        if fr_document is nothing then
            give back {ok: no, html: "", error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if is_record(fr_document) is no then
            give back {ok: no, html: "", error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if type_of(fr_document.blocks) is not "list" then
            give back {ok: no, html: "", error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        set fr_outer_html to no
        if MarkdownHtml.html_active() is no then
            MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
            set fr_outer_html to yes
        end
        set fr_outer_inline to no
        if MarkdownInline.render_active() is no then
            MarkdownInline.render_begin(MarkdownInline.render_default_limit())
            set fr_outer_inline to yes
        end
        set fr_output to ""
        set fr_caught to no
        set fr_failed to no
        set fr_code to ""
        set fr_truncated to no
        try
            try
                set fr_output to MarkdownHtml.render_fragment_core(fr_document)
            catch error
                set fr_caught to yes
            end
            if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes or fr_caught is yes then
                set fr_failed to yes
            end
            set fr_code to MarkdownHtml.html_error_code()
            set fr_truncated to MarkdownHtml.html_truncated()
            if fr_caught is yes and fr_code is "" then
                set fr_code to "render_failed"
            end
        finally
            if fr_outer_inline is yes then
                MarkdownInline.render_end()
            end
            if fr_outer_html is yes then
                MarkdownHtml.html_end()
            end
        end
        if fr_failed is yes then
            if fr_code is "" then
                set fr_code to "render_failed"
            end
        else if fr_truncated is yes then
            set fr_failed to yes
            set fr_code to "truncated"
        end
        if fr_failed is yes then
            set fr_error to "HTML rendering failed"
            if fr_code is "truncated" then
                set fr_error to "HTML rendering exceeded its size or work budget"
            else if fr_code is "budget_exhausted" then
                set fr_error to "HTML rendering exceeded its size or work budget"
            else if fr_code is "unknown_block" then
                set fr_error to "document contains an unsupported block"
            else if fr_code is "invalid_block" then
                set fr_error to "document contains an invalid block"
            end
            give back {ok: no, html: "", error: fr_error, error_code: fr_code, truncated: fr_truncated}
        end
        if is_text(fr_output) is no then
            give back {ok: no, html: "", error: "HTML renderer produced invalid output", error_code: "invalid_output", truncated: no}
        end
        give back {ok: yes, html: fr_output, error: "", error_code: "", truncated: no}
    end

    to render_fragment(f1_value)
        try
            give back MarkdownHtml.render_fragment_inner(f1_value)
        catch error
            give back ""
        end
    end

    to render_fragment_inner(f1_value)
        set ff_result to MarkdownHtml.render_fragment_result(f1_value)
        if is_record(ff_result) is yes and ff_result.ok is yes and is_text(ff_result.html) is yes then
            give back ff_result.html
        end
        give back ""
    end

    to render_fragment_core(f1_value)
        if MarkdownHtml.html_active() is yes then
            give back MarkdownHtml.render_fragment_core_active(f1_value)
        end
        MarkdownHtml.html_begin(MAX_HTML_WORK, MAX_HTML_TABLE_ROWS_TOTAL)
        set f1_outer_result to ""
        try
            set f1_outer_result to MarkdownHtml.render_fragment_core_active(f1_value)
        finally
            MarkdownHtml.html_end()
        end
        give back f1_outer_result
    end

    to render_fragment_core_active(f1_value)
        import MarkdownInline
        import MarkdownParser
        set f1_document to f1_value
        if is_text(f1_value) then
            set f1_document to MarkdownParser.parse(f1_value)
        end
        if f1_document is nothing or is_record(f1_document) is no then
            MarkdownHtml.html_mark_failed_with("invalid_input", no)
            give back ""
        end
        if f1_document.ok is no then
            set f1_parse_code to "invalid_document"
            if is_text(f1_document.code) is yes and f1_document.code is not "" then
                set f1_parse_code to f1_document.code
            end
            MarkdownHtml.html_mark_failed_with(f1_parse_code, no)
            give back ""
        end
        if type_of(f1_document.blocks) is not "list" then
            MarkdownHtml.html_mark_failed_with("invalid_input", no)
            give back ""
        end
        set f1_parts to []
        set f1_total_len to 0
        set f1_total_cells to 0
        if length(f1_document.blocks) > MAX_HTML_BLOCKS then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        set f1_blocks to MarkdownHtml.cap_items(f1_document.blocks, MAX_HTML_BLOCKS)
        set f1_block_cost to length(f1_blocks) * 2
        if f1_block_cost > 0 then
            if MarkdownHtml.html_charge(f1_block_cost) is no then
                give back ""
            end
        end
        // Preflight every block before emitting any HTML so aliased tables
        // cannot repeatedly scan rows during incremental rendering. Count
        // aggregate rows up front as well; a fragment cannot exceed the
        // cross-table row budget even when every block aliases one table.
        set f1_preflight_rows to 0
        set f1_inline_used to 0
        set f1_inline_limit to MarkdownInline.render_default_limit()
        for each f1_block in f1_blocks
            if is_record(f1_block) is yes then
                if f1_block.type is "table" then
                    if type_of(f1_block.rows) is "list" then
                        set f1_preflight_rows to f1_preflight_rows + length(f1_block.rows)
                        if f1_preflight_rows > MAX_HTML_TABLE_ROWS_TOTAL then
                            MarkdownHtml.html_mark_truncated()
                            give back ""
                        end
                    end
                end
            end
            set f1_block_cells to MarkdownHtml.block_table_cells(f1_block, MAX_HTML_TABLE_CELLS_TOTAL - f1_total_cells)
            if MarkdownHtml.html_failed() is yes then
                give back ""
            end
            if f1_block_cells > MAX_HTML_TABLE_CELLS_TOTAL - f1_total_cells then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            set f1_total_cells to f1_total_cells + f1_block_cells
            // Bound aliased inline node lists across blocks up front so many
            // blocks sharing one inline list cannot force repeated rendering
            // before the shared inline render budget finally trips.
            set f1_block_inline to MarkdownHtml.block_inline_node_count(f1_block, f1_inline_limit - f1_inline_used)
            if f1_block_inline > f1_inline_limit - f1_inline_used then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            set f1_inline_used to f1_inline_used + f1_block_inline
        end
        for each f1_block in f1_blocks
            if is_record(f1_block) is no then
                MarkdownHtml.html_mark_failed_with("invalid_block", no)
                give back ""
            end
            if MarkdownHtml.known_block_type(f1_block.type) is no then
                MarkdownHtml.html_mark_failed_with("unknown_block", no)
                give back ""
            end
            set f1_rendered to MarkdownHtml.render_block(f1_block)
            if MarkdownHtml.html_failed() is yes or MarkdownInline.render_failed() is yes then
                give back ""
            end
            if f1_rendered is "" then
                MarkdownHtml.html_mark_failed_with("render_failed", no)
                give back ""
            end
            set f1_rendered_bytes to MarkdownHtml.text_byte_size(f1_rendered)
            if f1_total_len + f1_rendered_bytes > MAX_HTML_OUTPUT_BYTES then
                MarkdownHtml.html_mark_truncated()
                give back ""
            end
            set f1_total_len to f1_total_len + f1_rendered_bytes + 1
            append("f1_parts", f1_rendered)
        end
        set f1_output to join(f1_parts, "\n")
        if MarkdownHtml.text_byte_size(f1_output) > MAX_HTML_OUTPUT_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        give back f1_output
    end

    to explicit_title_text(et_value)
        import MarkdownInline
        set et_text to MarkdownHtml.field_text(et_value)
        if et_text is "" then
            give back ""
        end
        if MarkdownInline.has_control_char(et_text) is yes then
            give back ""
        end
        give back et_text
    end

    to title_field_text(tf_value)
        import MarkdownInline
        set tf_text to ""
        if is_text(tf_value) is yes then
            set tf_text to tf_value
        else if tf_value is nothing then
            give back ""
        else
            try
                set tf_text to to_text(tf_value)
            catch error
                give back ""
            end
        end
        if length(tf_text) > MAX_TITLE_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        set tf_checked to MarkdownHtml.field_text(tf_text)
        if tf_checked is "" then
            give back ""
        end
        if MarkdownInline.has_control_char(tf_checked) is yes then
            give back ""
        end
        if text.index_of(tf_checked, bytes.text([0])) is not nothing then
            give back ""
        end
        if MarkdownHtml.text_byte_size(tf_checked) > MAX_TITLE_BYTES then
            MarkdownHtml.html_mark_truncated()
            give back ""
        end
        give back tf_checked
    end

    to document_title(f2_document)
        import MarkdownInline
        import MarkdownParser
        if f2_document is nothing or is_record(f2_document) is no then
            give back "Markdown"
        end
        if type_of(f2_document.outline) is not "list" then
            give back "Markdown"
        end
        // Scan at most MAX_TITLE_HEADINGS entries in one pass and cap each
        // candidate title's size, charging the shared HTML budget when active.
        set f2_fallback to ""
        set f2_count to length(f2_document.outline)
        if f2_count > MAX_TITLE_HEADINGS then
            set f2_count to MAX_TITLE_HEADINGS
        end
        set f2_index to 0
        while f2_index < f2_count
            if MarkdownHtml.html_active() is yes then
                if MarkdownHtml.html_charge(1) is no then
                    break
                end
            end
            set f2_heading to f2_document.outline[f2_index]
            if is_record(f2_heading) is yes then
                set f2_text to MarkdownHtml.title_field_text(f2_heading.text)
                if trim(f2_text) is not "" then
                    if f2_heading.level is 1 then
                        give back f2_text
                    end
                    if f2_fallback is "" then
                        set f2_fallback to f2_text
                    end
                end
            end
            set f2_index to f2_index + 1
        end
        if f2_fallback is not "" then
            give back f2_fallback
        end
        give back "Markdown"
    end

    to fallback_document_html()
        give back "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><title>Markdown</title></head><body><main></main></body></html>"
    end

    to fallback_document_with_title(fbt_title, fbt_document)
        import MarkdownInline
        if is_text(fbt_title) is yes then
            if MarkdownHtml.text_byte_size(fbt_title) > MAX_HTML_OUTPUT_BYTES then
                give back MarkdownHtml.fallback_document_html()
            end
        end
        set fbt_page_title to MarkdownHtml.explicit_title_text(fbt_title)
        if trim(fbt_page_title) is "" then
            set fbt_page_title to MarkdownHtml.document_title(fbt_document)
        end
        if MarkdownInline.escaped_byte_upper_bound(fbt_page_title) > MAX_HTML_OUTPUT_BYTES then
            give back MarkdownHtml.fallback_document_html()
        end
        set fbt_escaped_title to MarkdownInline.escape_html(fbt_page_title)
        if fbt_escaped_title is "" then
            set fbt_escaped_title to "Markdown"
        end
        set fbt_lines to []
        append("fbt_lines", "<!DOCTYPE html>")
        append("fbt_lines", "<html lang=\"en\">")
        append("fbt_lines", "<head>")
        append("fbt_lines", "<meta charset=\"utf-8\">")
        append("fbt_lines", "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">")
        append("fbt_lines", "<title>" + fbt_escaped_title + "</title>")
        append("fbt_lines", "</head>")
        append("fbt_lines", "<body>")
        append("fbt_lines", "<main>")
        append("fbt_lines", "</main>")
        append("fbt_lines", "</body>")
        append("fbt_lines", "</html>")
        set fbt_output to join(fbt_lines, "\n")
        if MarkdownHtml.text_byte_size(fbt_output) > MAX_HTML_OUTPUT_BYTES then
            give back MarkdownHtml.fallback_document_html()
        end
        give back fbt_output
    end

    to render_document_result(f3_value, f3_title)
        try
            give back MarkdownHtml.render_document_result_inner(f3_value, f3_title)
        catch error
            give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "cannot render HTML document", error_code: "render_failed", truncated: no}
        end
    end

    to render_document_result_inner(f3_value, f3_title)
        import MarkdownInline
        import MarkdownParser
        if is_text(f3_title) is yes then
            if MarkdownHtml.text_byte_size(f3_title) > MAX_HTML_OUTPUT_BYTES then
                give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "rendered HTML document is too large", error_code: "too_large", truncated: yes}
            end
        end
        set rd_document to f3_value
        if is_text(f3_value) is yes then
            set rd_parsed to MarkdownParser.parse(f3_value)
            if is_record(rd_parsed) is no then
                give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "cannot render invalid markdown document", error_code: "invalid_document", truncated: no}
            end
            if rd_parsed.ok is no then
                set rd_code to "invalid_document"
                if is_text(rd_parsed.code) is yes and rd_parsed.code is not "" then
                    set rd_code to rd_parsed.code
                end
                give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "cannot render invalid markdown document", error_code: rd_code, truncated: no}
            end
            set rd_document to rd_parsed
        else if is_record(f3_value) is yes then
            if f3_value.ok is no then
                set rd_code to "invalid_document"
                if is_text(f3_value.code) is yes and f3_value.code is not "" then
                    set rd_code to f3_value.code
                end
                give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "cannot render invalid document", error_code: rd_code, truncated: no}
            end
        end
        if rd_document is nothing then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if is_record(rd_document) is no then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        if type_of(rd_document.blocks) is not "list" then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(f3_title, nothing), error: "invalid document for rendering", error_code: "invalid_input", truncated: no}
        end
        set rd_page_title to MarkdownHtml.explicit_title_text(f3_title)
        if trim(rd_page_title) is "" then
            set rd_page_title to MarkdownHtml.document_title(rd_document)
        end
        if MarkdownInline.escaped_byte_upper_bound(rd_page_title) > MAX_HTML_OUTPUT_BYTES then
            give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "rendered HTML document is too large", error_code: "too_large", truncated: yes}
        end
        set rd_fragment_result to MarkdownHtml.render_fragment_result(rd_document)
        if rd_fragment_result.ok is no then
            give back {ok: no, html: MarkdownHtml.fallback_document_with_title(rd_page_title, rd_document), error: rd_fragment_result.error, error_code: rd_fragment_result.error_code, truncated: rd_fragment_result.truncated}
        end
        set rd_lines to []
        append("rd_lines", "<!DOCTYPE html>")
        append("rd_lines", "<html lang=\"en\">")
        append("rd_lines", "<head>")
        append("rd_lines", "<meta charset=\"utf-8\">")
        append("rd_lines", "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">")
        append("rd_lines", "<title>" + MarkdownInline.escape_html(rd_page_title) + "</title>")
        append("rd_lines", "<style>body{font-family:system-ui,sans-serif;max-width:52rem;margin:2rem auto;padding:0 1rem;line-height:1.55;color:#1f2328}pre{background:#f6f8fa;padding:1rem;overflow:auto;border-radius:6px}code{font-family:ui-monospace,monospace}blockquote{border-left:4px solid #d0d7de;margin:0;padding-left:1rem;color:#57606a}table{border-collapse:collapse}td,th{border:1px solid #d0d7de;padding:.35rem .6rem}</style>")
        append("rd_lines", "</head>")
        append("rd_lines", "<body>")
        append("rd_lines", "<main>")
        if rd_fragment_result.html is not "" then
            append("rd_lines", rd_fragment_result.html)
        end
        append("rd_lines", "</main>")
        append("rd_lines", "</body>")
        append("rd_lines", "</html>")
        set rd_output to join(rd_lines, "\n")
        if MarkdownHtml.text_byte_size(rd_output) > MAX_HTML_OUTPUT_BYTES then
            give back {ok: no, html: MarkdownHtml.fallback_document_html(), error: "rendered HTML document is too large", error_code: "too_large", truncated: yes}
        end
        give back {ok: yes, html: rd_output, error: "", error_code: "", truncated: no}
    end

    to render_document(f3_value, f3_title)
        try
            give back MarkdownHtml.render_document_inner(f3_value, f3_title)
        catch error
            give back "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><title>Markdown</title></head><body><main></main></body></html>"
        end
    end

    to render_document_inner(f3_value, f3_title)
        set f3_result to MarkdownHtml.render_document_result_inner(f3_value, f3_title)
        if is_record(f3_result) is yes then
            if is_text(f3_result.html) is yes and f3_result.html is not "" then
                give back f3_result.html
            end
        end
        give back MarkdownHtml.fallback_document_html()
    end

    to to_html(f4_value, f4_title)
        import MarkdownInline
        import MarkdownParser
        give back MarkdownHtml.render_document(f4_value, f4_title)
    end

    export all
end
