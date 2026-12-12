# S3 observation checklist — iPhone 6s + Apple TV

TASK-061 is human-only. No agent can run it or claim `S3`. This sheet is the
checklist for the ten-minute observation; record the result in
`qa/reports/FEAT-012-s3-observation.md` (TASK-061).

## Preconditions

- [ ] Signed app installed on the iPhone 6s (provisioning profile current).
- [ ] iPhone 6s and Apple TV on the same Wi-Fi.
- [ ] Home app pairing complete for PlayTwo.
- [ ] `_hap._tcp` and `_airplay._tcp` visible for PlayTwo (Bonjour browser or
      the exported log).
- [ ] App in the foreground on the iPhone 6s.

## Steps

1. Note the app commit (`git rev-parse HEAD` on the build machine) and the time.
2. On the Apple TV, select PlayTwo as the audio output and start playback.
3. Listen for ten minutes without pausing.
4. Export the PlayTwo diagnostic log after the session and record its path.

## Evidence to capture

```sh
grep -E 'SETUP|RECORD|NTP|decrypt|underrun' <exported-log> | tail -50
```

The log should show:

- `_hap._tcp` publication
- pair-verify
- `SETUP` 200 with `Session`
- `RECORD` 200
- NTP requests answered
- type-96 RTP packets decrypted
- no repeated underrun or decode failure

## Outcome

- [ ] Audio heard on the phone speaker for ten minutes, no interruption →
      record `S3` met.
- [ ] Silent audio, rejected session, repeated underruns → record
      `FAIL`/`BLOCKED` with the symptom and the first `SETUP`/`RECORD` capture;
      open a `DEC-###` instead of patching around it.

Record the date, commit and log path with the outcome. Until then `S3` is not
claimed.
