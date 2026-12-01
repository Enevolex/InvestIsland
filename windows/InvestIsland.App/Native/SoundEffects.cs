using System.IO;
using System.Media;

namespace InvestIsland.App.Native;

/// <summary>
/// Generates and plays gentle, macOS-inspired crystalline chimes ("Glass" & "Pop")
/// using in-memory 16-bit PCM WAV buffers so Windows never plays harsh system error beeps.
/// </summary>
public static class SoundEffects
{
    private const int SampleRate = 44100;
    private static readonly Lazy<byte[]> GlassAlertWav = new(BuildGlassChimeWav);
    private static readonly Lazy<byte[]> SoftNewsPopWav = new(BuildSoftPopWav);

    public static void PlayAlertChime() => PlayAsync(GlassAlertWav.Value);

    public static void PlayNewsChime() => PlayAsync(SoftNewsPopWav.Value);

    private static void PlayAsync(byte[] wavData)
    {
        _ = Task.Run(() =>
        {
            try
            {
                using var ms = new MemoryStream(wavData, writable: false);
                using var player = new SoundPlayer(ms);
                player.PlaySync();
            }
            catch
            {
                // Ignore if audio output device is unavailable
            }
        });
    }

    /// <summary>
    /// Soft crystalline two-tone chime inspired by macOS "Glass" notification sound.
    /// Warm C6 + E6 + G6 harmonics with silky attack and smooth exponential decay.
    /// </summary>
    private static byte[] BuildGlassChimeWav()
    {
        const double durationSec = 0.56;
        int sampleCount = (int)(SampleRate * durationSec);
        var samples = new short[sampleCount];

        for (int i = 0; i < sampleCount; i++)
        {
            double t = i / (double)SampleRate;

            // Smooth 8ms cosine attack eliminates any click
            double attack = t < 0.008 ? 0.5 * (1.0 - Math.Cos(Math.PI * t / 0.008)) : 1.0;

            // Primary crystal note (C6 = 1046.5 Hz + subtle harmonic shimmer)
            double env1 = attack * Math.Exp(-t * 6.2);
            double tone1 =
                0.55 * Math.Sin(2.0 * Math.PI * 1046.50 * t) +
                0.24 * Math.Sin(2.0 * Math.PI * 1567.98 * t) +
                0.14 * Math.Sin(2.0 * Math.PI * 2093.00 * t) +
                0.07 * Math.Sin(2.0 * Math.PI * 2637.02 * t);

            // Delicate second harmonic sparkle entering at 55ms (E6 = 1318.5 Hz)
            double tone2 = 0.0;
            if (t >= 0.055)
            {
                double t2 = t - 0.055;
                double attack2 = t2 < 0.008 ? 0.5 * (1.0 - Math.Cos(Math.PI * t2 / 0.008)) : 1.0;
                double env2 = attack2 * Math.Exp(-t2 * 7.2);
                tone2 = env2 * (
                    0.50 * Math.Sin(2.0 * Math.PI * 1318.51 * t2) +
                    0.22 * Math.Sin(2.0 * Math.PI * 2637.02 * t2));
            }

            // Tail fade-out in final 30ms
            double tail = t > durationSec - 0.03 ? Math.Max(0.0, (durationSec - t) / 0.03) : 1.0;
            double value = (env1 * tone1 * 0.62 + tone2 * 0.42) * tail * 0.24;
            samples[i] = (short)Math.Clamp(value * short.MaxValue, short.MinValue, short.MaxValue);
        }

        return EncodePcm16MonoWav(samples);
    }

    /// <summary>
    /// Subtle, friendly droplet/chime inspired by macOS "Pop" for breaking news banners.
    /// </summary>
    private static byte[] BuildSoftPopWav()
    {
        const double durationSec = 0.24;
        int sampleCount = (int)(SampleRate * durationSec);
        var samples = new short[sampleCount];

        for (int i = 0; i < sampleCount; i++)
        {
            double t = i / (double)SampleRate;
            double attack = t < 0.006 ? 0.5 * (1.0 - Math.Cos(Math.PI * t / 0.006)) : 1.0;

            // Gentle rising droplet (G5 784Hz -> C6 1046.5Hz)
            double env1 = attack * Math.Exp(-t * 16.0);
            double note1 = Math.Sin(2.0 * Math.PI * 783.99 * t) + 0.18 * Math.Sin(2.0 * Math.PI * 1567.98 * t);

            double note2 = 0.0;
            if (t >= 0.045)
            {
                double t2 = t - 0.045;
                double attack2 = t2 < 0.006 ? 0.5 * (1.0 - Math.Cos(Math.PI * t2 / 0.006)) : 1.0;
                double env2 = attack2 * Math.Exp(-t2 * 13.5);
                note2 = env2 * (Math.Sin(2.0 * Math.PI * 1046.50 * t2) + 0.15 * Math.Sin(2.0 * Math.PI * 2093.00 * t2));
            }

            double tail = t > durationSec - 0.02 ? Math.Max(0.0, (durationSec - t) / 0.02) : 1.0;
            double value = (env1 * note1 * 0.45 + note2 * 0.55) * tail * 0.20;
            samples[i] = (short)Math.Clamp(value * short.MaxValue, short.MinValue, short.MaxValue);
        }

        return EncodePcm16MonoWav(samples);
    }

    private static byte[] EncodePcm16MonoWav(short[] samples)
    {
        int dataSize = samples.Length * 2;
        using var ms = new MemoryStream(44 + dataSize);
        using var bw = new BinaryWriter(ms);

        bw.Write("RIFF"u8);
        bw.Write(36 + dataSize);
        bw.Write("WAVE"u8);

        bw.Write("fmt "u8);
        bw.Write(16);               // PCM chunk size
        bw.Write((short)1);         // AudioFormat = PCM
        bw.Write((short)1);         // Channels = Mono
        bw.Write(SampleRate);       // SampleRate
        bw.Write(SampleRate * 2);   // ByteRate
        bw.Write((short)2);         // BlockAlign
        bw.Write((short)16);        // BitsPerSample

        bw.Write("data"u8);
        bw.Write(dataSize);
        for (int i = 0; i < samples.Length; i++)
            bw.Write(samples[i]);

        return ms.ToArray();
    }
}
