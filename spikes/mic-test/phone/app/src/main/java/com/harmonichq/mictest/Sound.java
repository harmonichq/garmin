package com.harmonichq.mictest;

import java.io.ByteArrayOutputStream;

/** 16 kHz mono 16-bit sound that may still be arriving. Each reader starts at the beginning. */
final class Sound {
    static final int RATE = 16000;
    private final ByteArrayOutputStream all = new ByteArrayOutputStream();
    private boolean ended;

    static Sound whole(byte[] pcm) {
        Sound s = new Sound();
        s.add(pcm);
        s.end();
        return s;
    }

    synchronized void add(byte[] pcm) { all.writeBytes(pcm); notifyAll(); }
    synchronized void end() { ended = true; notifyAll(); }
    synchronized int length() { return all.size(); }
    synchronized boolean ended() { return ended; }
    synchronized byte[] bytes() { return all.toByteArray(); }
    long ms() { return length() * 1000L / 2 / RATE; }

    /** The next piece from {@code from}, waiting for a full one. Shorter only at the end, where it is then empty. */
    synchronized byte[] read(int from, int size) throws InterruptedException {
        while (!ended && all.size() < from + size) wait();
        return java.util.Arrays.copyOfRange(all.toByteArray(), from, Math.min(all.size(), from + size));
    }
}
