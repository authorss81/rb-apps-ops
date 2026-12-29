test "bench hash"
    set t_big to "a"
    set t_i to 0
    while t_i < 1024
        set t_big to t_big + t_big
        set t_i to t_i + 1
    end
    set t_start to time.now().seconds
    set t_h to hash.sha256(t_big)
    set t_mid to time.now().seconds
    say to_text(length(t_big)) + " " + to_text(t_mid - t_start) + " " + length(t_h)
    set t_start2 to time.now().nanoseconds
    set t_j to 0
    while t_j < 10000
        set t_h to hash.sha256("abcdefghijklmnopqrstuvwxyz0123456789")
        set t_j to t_j + 1
    end
    set t_end to time.now().nanoseconds
    say to_text(t_end - t_start2)
end
