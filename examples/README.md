# Postcard examples

## Dispatch commands on one channel

In a [Postcard project](../docs/guide.md), run [variants.nim](variants.nim).
The same receiver handles a target speed and a stop command with no payload fields.

<!-- example: variants.nim -->

```sh
nimony c -r variants.nim
```

```text
Run the fan at 1200 rpm
Stop the fan
```

## Sensor readings and device updates

| File | What to try |
| --- | --- |
| [reading.nim](reading.nim) | Raise an alert when a temperature exceeds a threshold. |
| [compatibility.nim](compatibility.nim) | See which model changes silently alter a sensor reading. |
| [borrowed.nim](borrowed.nim) | Limit the size of an update and forward it to a device. |
