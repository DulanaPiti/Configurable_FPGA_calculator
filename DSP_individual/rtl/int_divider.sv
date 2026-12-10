// Restoring division with configurable steps per clock.
// Signed division truncates toward zero; remainder has dividend sign.
// MIN/-1 wraps to MIN and sets overflow.
module int_divider #(
    parameter integer STEPS = 1
)(
    input  logic clk, rst, start, signed_mode,
    input  logic [2:0] width_sel,
    input  logic [127:0] a, b,
    output logic busy, done, error, divide_by_zero, overflow,
    output logic [127:0] quotient, remainder
);

    function automatic integer bits_for(input logic [2:0] s);
        case (s)
            0: bits_for = 8;
            1: bits_for = 16;
            2: bits_for = 32;
            3: bits_for = 64;
            4: bits_for = 128;
            default: bits_for = 8;
        endcase
    endfunction

    function automatic [127:0] extend_n(
        input logic [127:0] v,
        input integer w,
        input logic s
    );
        begin
            case (w)
                8:   extend_n = {{120{(s && v[7])}}, v[7:0]};
                16:  extend_n = {{112{(s && v[15])}}, v[15:0]};
                32:  extend_n = {{96{(s && v[31])}}, v[31:0]};
                64:  extend_n = {{64{(s && v[63])}}, v[63:0]};
                128: extend_n = v;
                default: extend_n = 128'd0;
            endcase
        end
    endfunction

    integer n, left, j, wn;
    logic [127:0] mask, aa, bb, amag, bmag;
    logic [127:0] den, q, qn, mask_saved, qsign, rsign;
    logic [128:0] remreg, rn, trial;
    logic na, nb, negq, negr, sm;

    always_comb begin
        n = bits_for(width_sel);
        mask = {128{1'b1}} >> (128 - n);
        aa = a & mask;
        bb = b & mask;
        na = signed_mode && aa[n-1];
        nb = signed_mode && bb[n-1];

        amag = na ? ((~aa + 128'd1) & mask) : aa;
        bmag = nb ? ((~bb + 128'd1) & mask) : bb;

        qn = q;
        rn = remreg;
        trial = 0;

        for (j = 0; j < STEPS; j = j + 1) begin
            if (j < left) begin
                trial = rn << 1;

                case (wn)
                    8:   trial[0] = qn[7];
                    16:  trial[0] = qn[15];
                    32:  trial[0] = qn[31];
                    64:  trial[0] = qn[63];
                    128: trial[0] = qn[127];
                    default: trial[0] = 1'b0;
                endcase

                qn = (qn << 1) & mask_saved;

                if (trial >= {1'b0, den}) begin
                    rn = trial - {1'b0, den};
                    qn[0] = 1'b1;
                end else begin
                    rn = trial;
                end
            end
        end

        qsign = negq ? (~q + 128'd1) : q;
        rsign = negr ? (~remreg[127:0] + 128'd1) : remreg[127:0];
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            busy <= 0;
            done <= 0;
            error <= 0;
            divide_by_zero <= 0;
            overflow <= 0;
            quotient <= 0;
            remainder <= 0;
            den <= 0;
            q <= 0;
            remreg <= 0;
            left <= 0;
            wn <= 8;
            mask_saved <= 0;
            negq <= 0;
            negr <= 0;
            sm <= 0;
        end else begin
            done <= 0;

            if (start && !busy) begin
                error <= width_sel > 4;
                divide_by_zero <= 0;
                overflow <= 0;

                if (width_sel > 4) begin
                    quotient <= 0;
                    remainder <= 0;
                    done <= 1;
                end else if (bb == 0) begin
                    divide_by_zero <= 1;
                    quotient <= extend_n(mask, n, signed_mode);
                    remainder <= extend_n(aa, n, signed_mode);
                    done <= 1;
                end else begin
                    busy <= 1;
                    den <= bmag;
                    q <= amag;
                    remreg <= 0;
                    left <= n;
                    wn <= n;
                    mask_saved <= mask;
                    negq <= na ^ nb;
                    negr <= na;
                    sm <= signed_mode;
                    overflow <= signed_mode
                             && (aa == (128'd1 << (n-1)))
                             && (bb == mask);
                end
            end else if (busy) begin
                if (left == 0) begin
                    // Finalize using the registered unsigned results.
                    quotient <= extend_n(qsign, wn, sm);
                    remainder <= extend_n(rsign, wn, sm);
                    busy <= 0;
                    done <= 1;
                end else begin
                    // Perform division steps and register their results.
                    q <= qn;
                    remreg <= rn;

                    if (left <= STEPS)
                        left <= 0;
                    else
                        left <= left - STEPS;
                end
            end
        end
    end
endmodule
