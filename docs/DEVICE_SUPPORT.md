# Device compatibility reports

Match firmware version, board, sensor and executable checksum together. Record
each feature independently as verified, failed or untested for that setup.
An executable checksum identifies a build and does not establish authenticity.

| Report | Hardware | Reported observations | Still to verify |
| --- | --- | --- | --- |
| [#4](https://github.com/Bunkerschild/LSCamoflash/issues/4) | IPC202KS2M | Overlay created, web UI unreachable | DHCP and startup logs |
| [#7](https://github.com/Bunkerschild/LSCamoflash/issues/7) | IPC-XC-C323 | Factory mode with #6, local H.264 and ONVIF | Cold boot and concurrent runtime |
| [#10](https://github.com/Bunkerschild/LSCamoflash/issues/10) | SC2332 indoor PTZ | Web UI works, no RTSP reported on 1.03.2412 | Factory configuration |
| [#11](https://github.com/Bunkerschild/LSCamoflash/issues/11) | IPC286KS3 | Web UI and recording work, streaming tested with another toolkit | Local streaming under LSCamoflash |
| [#12](https://github.com/Bunkerschild/LSCamoflash/issues/12) | IPC167KM / MIS2006 | Modified setup serves 1080p H.265 with AAC | Substream returned 454, integration pending |

These are contributor reports. Recheck against the target release before claiming support.

## Reproduction checklist

- Record the release, exact hardware revision, firmware and operating mode.
- Check network association, address assignment and default route separately.
- Test web UI, RTSP main and substreams, audio, ONVIF, PTZ and recording separately.
- Repeat after a cold boot. Record whether authentication was required.
- Keep unauthenticated services on an isolated network. Never publish passwords,
  serial numbers, device IDs, raw dumps or unredacted logs.
