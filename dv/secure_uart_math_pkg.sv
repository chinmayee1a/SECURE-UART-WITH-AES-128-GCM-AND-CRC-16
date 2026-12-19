package secure_uart_math_pkg;
  typedef bit [127:0] block128_t;
  typedef bit [95:0] iv96_t;
  typedef bit [7:0] byte_t;
  function automatic logic [7:0] ref_sbox(input [7:0] a);
        begin
            case (a)
                8'h00: ref_sbox=8'h63; 8'h01: ref_sbox=8'h7c; 8'h02: ref_sbox=8'h77; 8'h03: ref_sbox=8'h7b;
                8'h04: ref_sbox=8'hf2; 8'h05: ref_sbox=8'h6b; 8'h06: ref_sbox=8'h6f; 8'h07: ref_sbox=8'hc5;
                8'h08: ref_sbox=8'h30; 8'h09: ref_sbox=8'h01; 8'h0a: ref_sbox=8'h67; 8'h0b: ref_sbox=8'h2b;
                8'h0c: ref_sbox=8'hfe; 8'h0d: ref_sbox=8'hd7; 8'h0e: ref_sbox=8'hab; 8'h0f: ref_sbox=8'h76;
                8'h10: ref_sbox=8'hca; 8'h11: ref_sbox=8'h82; 8'h12: ref_sbox=8'hc9; 8'h13: ref_sbox=8'h7d;
                8'h14: ref_sbox=8'hfa; 8'h15: ref_sbox=8'h59; 8'h16: ref_sbox=8'h47; 8'h17: ref_sbox=8'hf0;
                8'h18: ref_sbox=8'had; 8'h19: ref_sbox=8'hd4; 8'h1a: ref_sbox=8'ha2; 8'h1b: ref_sbox=8'haf;
                8'h1c: ref_sbox=8'h9c; 8'h1d: ref_sbox=8'ha4; 8'h1e: ref_sbox=8'h72; 8'h1f: ref_sbox=8'hc0;
                8'h20: ref_sbox=8'hb7; 8'h21: ref_sbox=8'hfd; 8'h22: ref_sbox=8'h93; 8'h23: ref_sbox=8'h26;
                8'h24: ref_sbox=8'h36; 8'h25: ref_sbox=8'h3f; 8'h26: ref_sbox=8'hf7; 8'h27: ref_sbox=8'hcc;
                8'h28: ref_sbox=8'h34; 8'h29: ref_sbox=8'ha5; 8'h2a: ref_sbox=8'he5; 8'h2b: ref_sbox=8'hf1;
                8'h2c: ref_sbox=8'h71; 8'h2d: ref_sbox=8'hd8; 8'h2e: ref_sbox=8'h31; 8'h2f: ref_sbox=8'h15;
                8'h30: ref_sbox=8'h04; 8'h31: ref_sbox=8'hc7; 8'h32: ref_sbox=8'h23; 8'h33: ref_sbox=8'hc3;
                8'h34: ref_sbox=8'h18; 8'h35: ref_sbox=8'h96; 8'h36: ref_sbox=8'h05; 8'h37: ref_sbox=8'h9a;
                8'h38: ref_sbox=8'h07; 8'h39: ref_sbox=8'h12; 8'h3a: ref_sbox=8'h80; 8'h3b: ref_sbox=8'he2;
                8'h3c: ref_sbox=8'heb; 8'h3d: ref_sbox=8'h27; 8'h3e: ref_sbox=8'hb2; 8'h3f: ref_sbox=8'h75;
                8'h40: ref_sbox=8'h09; 8'h41: ref_sbox=8'h83; 8'h42: ref_sbox=8'h2c; 8'h43: ref_sbox=8'h1a;
                8'h44: ref_sbox=8'h1b; 8'h45: ref_sbox=8'h6e; 8'h46: ref_sbox=8'h5a; 8'h47: ref_sbox=8'ha0;
                8'h48: ref_sbox=8'h52; 8'h49: ref_sbox=8'h3b; 8'h4a: ref_sbox=8'hd6; 8'h4b: ref_sbox=8'hb3;
                8'h4c: ref_sbox=8'h29; 8'h4d: ref_sbox=8'he3; 8'h4e: ref_sbox=8'h2f; 8'h4f: ref_sbox=8'h84;
                8'h50: ref_sbox=8'h53; 8'h51: ref_sbox=8'hd1; 8'h52: ref_sbox=8'h00; 8'h53: ref_sbox=8'hed;
                8'h54: ref_sbox=8'h20; 8'h55: ref_sbox=8'hfc; 8'h56: ref_sbox=8'hb1; 8'h57: ref_sbox=8'h5b;
                8'h58: ref_sbox=8'h6a; 8'h59: ref_sbox=8'hcb; 8'h5a: ref_sbox=8'hbe; 8'h5b: ref_sbox=8'h39;
                8'h5c: ref_sbox=8'h4a; 8'h5d: ref_sbox=8'h4c; 8'h5e: ref_sbox=8'h58; 8'h5f: ref_sbox=8'hcf;
                8'h60: ref_sbox=8'hd0; 8'h61: ref_sbox=8'hef; 8'h62: ref_sbox=8'haa; 8'h63: ref_sbox=8'hfb;
                8'h64: ref_sbox=8'h43; 8'h65: ref_sbox=8'h4d; 8'h66: ref_sbox=8'h33; 8'h67: ref_sbox=8'h85;
                8'h68: ref_sbox=8'h45; 8'h69: ref_sbox=8'hf9; 8'h6a: ref_sbox=8'h02; 8'h6b: ref_sbox=8'h7f;
                8'h6c: ref_sbox=8'h50; 8'h6d: ref_sbox=8'h3c; 8'h6e: ref_sbox=8'h9f; 8'h6f: ref_sbox=8'ha8;
                8'h70: ref_sbox=8'h51; 8'h71: ref_sbox=8'ha3; 8'h72: ref_sbox=8'h40; 8'h73: ref_sbox=8'h8f;
                8'h74: ref_sbox=8'h92; 8'h75: ref_sbox=8'h9d; 8'h76: ref_sbox=8'h38; 8'h77: ref_sbox=8'hf5;
                8'h78: ref_sbox=8'hbc; 8'h79: ref_sbox=8'hb6; 8'h7a: ref_sbox=8'hda; 8'h7b: ref_sbox=8'h21;
                8'h7c: ref_sbox=8'h10; 8'h7d: ref_sbox=8'hff; 8'h7e: ref_sbox=8'hf3; 8'h7f: ref_sbox=8'hd2;
                8'h80: ref_sbox=8'hcd; 8'h81: ref_sbox=8'h0c; 8'h82: ref_sbox=8'h13; 8'h83: ref_sbox=8'hec;
                8'h84: ref_sbox=8'h5f; 8'h85: ref_sbox=8'h97; 8'h86: ref_sbox=8'h44; 8'h87: ref_sbox=8'h17;
                8'h88: ref_sbox=8'hc4; 8'h89: ref_sbox=8'ha7; 8'h8a: ref_sbox=8'h7e; 8'h8b: ref_sbox=8'h3d;
                8'h8c: ref_sbox=8'h64; 8'h8d: ref_sbox=8'h5d; 8'h8e: ref_sbox=8'h19; 8'h8f: ref_sbox=8'h73;
                8'h90: ref_sbox=8'h60; 8'h91: ref_sbox=8'h81; 8'h92: ref_sbox=8'h4f; 8'h93: ref_sbox=8'hdc;
                8'h94: ref_sbox=8'h22; 8'h95: ref_sbox=8'h2a; 8'h96: ref_sbox=8'h90; 8'h97: ref_sbox=8'h88;
                8'h98: ref_sbox=8'h46; 8'h99: ref_sbox=8'hee; 8'h9a: ref_sbox=8'hb8; 8'h9b: ref_sbox=8'h14;
                8'h9c: ref_sbox=8'hde; 8'h9d: ref_sbox=8'h5e; 8'h9e: ref_sbox=8'h0b; 8'h9f: ref_sbox=8'hdb;
                8'ha0: ref_sbox=8'he0; 8'ha1: ref_sbox=8'h32; 8'ha2: ref_sbox=8'h3a; 8'ha3: ref_sbox=8'h0a;
                8'ha4: ref_sbox=8'h49; 8'ha5: ref_sbox=8'h06; 8'ha6: ref_sbox=8'h24; 8'ha7: ref_sbox=8'h5c;
                8'ha8: ref_sbox=8'hc2; 8'ha9: ref_sbox=8'hd3; 8'haa: ref_sbox=8'hac; 8'hab: ref_sbox=8'h62;
                8'hac: ref_sbox=8'h91; 8'had: ref_sbox=8'h95; 8'hae: ref_sbox=8'he4; 8'haf: ref_sbox=8'h79;
                8'hb0: ref_sbox=8'he7; 8'hb1: ref_sbox=8'hc8; 8'hb2: ref_sbox=8'h37; 8'hb3: ref_sbox=8'h6d;
                8'hb4: ref_sbox=8'h8d; 8'hb5: ref_sbox=8'hd5; 8'hb6: ref_sbox=8'h4e; 8'hb7: ref_sbox=8'ha9;
                8'hb8: ref_sbox=8'h6c; 8'hb9: ref_sbox=8'h56; 8'hba: ref_sbox=8'hf4; 8'hbb: ref_sbox=8'hea;
                8'hbc: ref_sbox=8'h65; 8'hbd: ref_sbox=8'h7a; 8'hbe: ref_sbox=8'hae; 8'hbf: ref_sbox=8'h08;
                8'hc0: ref_sbox=8'hba; 8'hc1: ref_sbox=8'h78; 8'hc2: ref_sbox=8'h25; 8'hc3: ref_sbox=8'h2e;
                8'hc4: ref_sbox=8'h1c; 8'hc5: ref_sbox=8'ha6; 8'hc6: ref_sbox=8'hb4; 8'hc7: ref_sbox=8'hc6;
                8'hc8: ref_sbox=8'he8; 8'hc9: ref_sbox=8'hdd; 8'hca: ref_sbox=8'h74; 8'hcb: ref_sbox=8'h1f;
                8'hcc: ref_sbox=8'h4b; 8'hcd: ref_sbox=8'hbd; 8'hce: ref_sbox=8'h8b; 8'hcf: ref_sbox=8'h8a;
                8'hd0: ref_sbox=8'h70; 8'hd1: ref_sbox=8'h3e; 8'hd2: ref_sbox=8'hb5; 8'hd3: ref_sbox=8'h66;
                8'hd4: ref_sbox=8'h48; 8'hd5: ref_sbox=8'h03; 8'hd6: ref_sbox=8'hf6; 8'hd7: ref_sbox=8'h0e;
                8'hd8: ref_sbox=8'h61; 8'hd9: ref_sbox=8'h35; 8'hda: ref_sbox=8'h57; 8'hdb: ref_sbox=8'hb9;
                8'hdc: ref_sbox=8'h86; 8'hdd: ref_sbox=8'hc1; 8'hde: ref_sbox=8'h1d; 8'hdf: ref_sbox=8'h9e;
                8'he0: ref_sbox=8'he1; 8'he1: ref_sbox=8'hf8; 8'he2: ref_sbox=8'h98; 8'he3: ref_sbox=8'h11;
                8'he4: ref_sbox=8'h69; 8'he5: ref_sbox=8'hd9; 8'he6: ref_sbox=8'h8e; 8'he7: ref_sbox=8'h94;
                8'he8: ref_sbox=8'h9b; 8'he9: ref_sbox=8'h1e; 8'hea: ref_sbox=8'h87; 8'heb: ref_sbox=8'he9;
                8'hec: ref_sbox=8'hce; 8'hed: ref_sbox=8'h55; 8'hee: ref_sbox=8'h28; 8'hef: ref_sbox=8'hdf;
                8'hf0: ref_sbox=8'h8c; 8'hf1: ref_sbox=8'ha1; 8'hf2: ref_sbox=8'h89; 8'hf3: ref_sbox=8'h0d;
                8'hf4: ref_sbox=8'hbf; 8'hf5: ref_sbox=8'he6; 8'hf6: ref_sbox=8'h42; 8'hf7: ref_sbox=8'h68;
                8'hf8: ref_sbox=8'h41; 8'hf9: ref_sbox=8'h99; 8'hfa: ref_sbox=8'h2d; 8'hfb: ref_sbox=8'h0f;
                8'hfc: ref_sbox=8'hb0; 8'hfd: ref_sbox=8'h54; 8'hfe: ref_sbox=8'hbb; 8'hff: ref_sbox=8'h16;
                default: ref_sbox=8'h00;
            endcase
        end
    endfunction

  function automatic byte_t xtime(input byte_t a);
    xtime = {a[6:0],1'b0} ^ (a[7] ? 8'h1b : 8'h00);
  endfunction

  function automatic block128_t ref_aes128(input block128_t plaintext, input block128_t key);
    byte_t s[0:15]; byte_t rk[0:175]; byte_t t; byte_t rcon;
    byte_t a0,a1,a2,a3; block128_t result;
    integer i,r,c,k,base;
    begin
      for (i=0;i<16;i++) begin s[i]=plaintext[127-8*i -: 8]; rk[i]=key[127-8*i -: 8]; end
      rcon=8'h01;
      i=16;
      while(i<176) begin
        if ((i%16)==0) begin
          // Rotate/substitute the previous key word, then apply Rcon.
          rk[i]=rk[i-16]^ref_sbox(rk[i-3])^rcon;
          rk[i+1]=rk[i-15]^ref_sbox(rk[i-2]);
          rk[i+2]=rk[i-14]^ref_sbox(rk[i-1]);
          rk[i+3]=rk[i-13]^ref_sbox(rk[i-4]);
          rcon=xtime(rcon); i=i+4;
        end else begin
          rk[i]=rk[i-16]^rk[i-4]; i=i+1;   // byte-wise w[n] = w[n-4] ^ w[n-1]
        end
      end
      for(i=0;i<16;i++) s[i]=s[i]^rk[i];
      for(r=1;r<=10;r++) begin
        for(i=0;i<16;i++) s[i]=ref_sbox(s[i]);
        // AES state is column-major; shift rows by byte index.
        t=s[1]; s[1]=s[5]; s[5]=s[9]; s[9]=s[13]; s[13]=t;
        t=s[2]; s[2]=s[10]; s[10]=t; t=s[6]; s[6]=s[14]; s[14]=t;
        // Row 3 shifts left by three bytes: [s3,s7,s11,s15] -> [s15,s3,s7,s11].
        t=s[15]; s[15]=s[11]; s[11]=s[7]; s[7]=s[3]; s[3]=t;
        if (r<10) begin
          for(c=0;c<4;c++) begin
            base=4*c; a0=s[base]; a1=s[base+1]; a2=s[base+2]; a3=s[base+3];
            s[base]=xtime(a0) ^ (xtime(a1)^a1) ^ a2 ^ a3;
            s[base+1]=a0 ^ xtime(a1) ^ (xtime(a2)^a2) ^ a3;
            s[base+2]=a0 ^ a1 ^ xtime(a2) ^ (xtime(a3)^a3);
            s[base+3]=(xtime(a0)^a0) ^ a1 ^ a2 ^ xtime(a3);
          end
        end
        for(i=0;i<16;i++) s[i]=s[i]^rk[r*16+i];
      end
      result='0; for(i=0;i<16;i++) result[127-8*i -: 8]=s[i];
      ref_aes128=result;
    end
  endfunction

  function automatic block128_t ref_gf128_mul(input block128_t x, input block128_t y);
    block128_t z,v; integer i;
    begin z='0; v=y;
      for(i=0;i<128;i++) begin
        if(x[127-i]) z=z^v;
        if(v[0]) v=(v>>1)^128'he1000000000000000000000000000000; else v=v>>1;
      end
      ref_gf128_mul=z;
    end
  endfunction

  function automatic logic [15:0] ref_crc_byte(input logic [15:0] crc, input byte_t data);
    logic [15:0] c; integer b;
    begin c=crc^{data,8'h00}; for(b=0;b<8;b++) c=c[15] ? ((c<<1)^16'h1021):(c<<1); ref_crc_byte=c; end
  endfunction

  function automatic block128_t ref_ghash(input block128_t h, input block128_t aad,
                                             input block128_t c0, input block128_t c1);
    block128_t y;
    begin
      y=ref_gf128_mul(aad,h);
      y=ref_gf128_mul(y^c0,h);
      y=ref_gf128_mul(y^c1,h);
      y=ref_gf128_mul(y^128'h00000000000000800000000000000100,h);
      ref_ghash=y;
    end
  endfunction

  function automatic void ref_gcm_encrypt(input block128_t key, input iv96_t iv, input block128_t aad,
                                 input block128_t p0, input block128_t p1,
                                 output block128_t c0, output block128_t c1, output block128_t tag);
    block128_t h,j0,ctr1,ctr2;
    begin
      h=ref_aes128(128'b0,key); j0={iv,32'h00000001}; ctr1={iv,32'h00000002}; ctr2={iv,32'h00000003};
      c0=p0^ref_aes128(ctr1,key); c1=p1^ref_aes128(ctr2,key);
      tag=ref_aes128(j0,key)^ref_ghash(h,aad,c0,c1);
    end
  endfunction

  // Receive-side reference: recompute the tag over the received IV/AAD/ciphertext
  // and decrypt. auth_ok is 1 only when the recomputed tag equals the received tag.
  function automatic void ref_gcm_decrypt_check(input block128_t key, input iv96_t iv,
                                 input block128_t aad, input block128_t c0, input block128_t c1,
                                 input block128_t tag,
                                 output bit auth_ok, output block128_t p0, output block128_t p1);
    block128_t h, calc_tag;
    begin
      h        = ref_aes128(128'b0, key);
      calc_tag = ref_aes128({iv,32'h00000001}, key) ^ ref_ghash(h, aad, c0, c1);
      auth_ok  = (calc_tag == tag);
      p0       = c0 ^ ref_aes128({iv,32'h00000002}, key);
      p1       = c1 ^ ref_aes128({iv,32'h00000003}, key);
    end
  endfunction

  // Independent NIST AES-GCM one-block/no-AAD known-answer helper.
  task automatic ref_gcm_nist_oneblock(
    input block128_t key, input iv96_t iv, input block128_t plaintext,
    output block128_t ciphertext, output block128_t tag);
    block128_t h, j0, ctr, y;
    begin
      h = ref_aes128(128'b0, key);
      j0 = {iv, 32'h00000001};
      ctr = {iv, 32'h00000002};
      ciphertext = plaintext ^ ref_aes128(ctr, key);
      y = ref_gf128_mul(ciphertext, h);
      y = ref_gf128_mul(y ^ 128'h00000000000000000000000000000080, h);
      tag = ref_aes128(j0, key) ^ y;
    end
  endtask
endpackage
