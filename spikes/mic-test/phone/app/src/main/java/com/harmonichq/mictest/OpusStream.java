package com.harmonichq.mictest;

import android.media.MediaCodec;
import android.media.MediaFormat;
import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayDeque;
import java.util.Arrays;

/**
 * Turns an Ogg Opus recording into sound as its bytes come, wherever they are cut. Android's own file reader needs the
 * whole file. A packet is decoded as soon as its last byte is here, without waiting for the rest of its Ogg page.
 */
final class OpusStream {
    private final Sound to;
    private byte[] bytes = {};
    private int at;
    private final ArrayDeque<Integer> segments = new ArrayDeque<>(); // the open page's lengths not read yet
    private final ByteArrayOutputStream packet = new ByteArrayOutputStream();
    private MediaCodec codec;
    int packets, pages;

    OpusStream(Sound to) { this.to = to; }

    void add(byte[] more) throws Exception {
        byte[] rest = Arrays.copyOfRange(bytes, at, bytes.length + more.length);
        System.arraycopy(more, 0, rest, bytes.length - at, more.length);
        bytes = rest;
        at = 0;
        while (true) {
            if (segments.isEmpty()) {
                if (bytes.length - at < 27) break;
                if (bytes[at] != 'O' || bytes[at + 1] != 'g' || bytes[at + 2] != 'g' || bytes[at + 3] != 'S') {
                    throw new IllegalStateException("no Ogg page after page " + pages);
                }
                int count = bytes[at + 26] & 255;
                if (bytes.length - at < 27 + count) break;
                for (int i = 0; i < count; i++) segments.add(bytes[at + 27 + i] & 255);
                at += 27 + count;
                pages++;
                continue;
            }
            int n = segments.peek();
            if (bytes.length - at < n) break;
            segments.remove();
            packet.write(bytes, at, n);
            at += n;
            if (n < 255) { // a length of 255 means the packet goes on
                packet(packet.toByteArray());
                packet.reset();
            }
        }
        if (codec != null) drain(5000, false);
    }

    /** After the last byte: the decoder's last sound. */
    void end() throws Exception {
        int i = input();
        codec.queueInputBuffer(i, 0, 0, packets * 20000L, MediaCodec.BUFFER_FLAG_END_OF_STREAM);
        drain(500000, true);
        close();
    }

    void close() { if (codec != null) codec.release(); codec = null; }

    private void packet(byte[] p) throws Exception {
        packets++;
        if (packets == 1) { open(p); return; }
        if (packets == 2) return; // the tags
        int i = input();
        codec.getInputBuffer(i).put(p);
        codec.queueInputBuffer(i, 0, p.length, (packets - 3) * 20000L, 0);
        drain(0, false);
    }

    private void open(byte[] head) throws Exception {
        if (!new String(head, 0, 8, "US-ASCII").equals("OpusHead")) throw new IllegalStateException("not Opus");
        int skip = (head[10] & 255) | (head[11] & 255) << 8;
        MediaFormat f = MediaFormat.createAudioFormat("audio/opus", 48000, head[9]);
        f.setByteBuffer("csd-0", ByteBuffer.wrap(head));
        f.setByteBuffer("csd-1", nanos(skip * 1_000_000_000L / 48000));
        f.setByteBuffer("csd-2", nanos(80_000_000));
        codec = MediaCodec.createDecoderByType("audio/opus");
        codec.configure(f, null, null, 0);
        codec.start();
    }

    private static ByteBuffer nanos(long n) {
        ByteBuffer b = ByteBuffer.allocate(8).order(ByteOrder.nativeOrder()).putLong(n);
        b.flip();
        return b;
    }

    private int input() throws Exception {
        while (true) {
            int i = codec.dequeueInputBuffer(10000);
            if (i >= 0) return i;
            drain(0, false);
        }
    }

    private void drain(long waitUs, boolean toEnd) {
        MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
        while (true) {
            int o = codec.dequeueOutputBuffer(info, waitUs);
            if (o == MediaCodec.INFO_TRY_AGAIN_LATER) return;
            if (o < 0) continue;
            byte[] piece = new byte[info.size];
            codec.getOutputBuffer(o).get(piece);
            MediaFormat made = codec.getOutputFormat(o);
            codec.releaseOutputBuffer(o, false);
            to.add(Words.resample(piece, made.getInteger(MediaFormat.KEY_SAMPLE_RATE), made.getInteger(MediaFormat.KEY_CHANNEL_COUNT)));
            if (toEnd && (info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) return;
        }
    }
}
