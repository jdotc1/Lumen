# Job lists

`LumenJobList` shows the work an app has queued, is doing or has done, one row for each `LumenJob`, in
the order given. The app owns the jobs and their states; the list draws them and reports what the
person asks for.

```swift
LumenJobList(jobs,
             onCancel: { id in cancel(id) },
             onRetry: { id in retry(id) },
             onRemove: { id in jobs.removeAll { $0.id == id } })
```

A `LumenJob` has an `id` that is unique in the list, a title, an optional `detail` line, an optional
`systemImage` shown while it runs, and a `LumenJobState`:

| State | Under the title | Buttons |
|---|---|---|
| `.waiting` | an empty track, then the detail or “Waiting” | cancel |
| `.running(progress:)` | a `LumenProgressBar`, then the detail or “Running” | cancel |
| `.finished` | the detail or “Finished” | remove |
| `.failed(message)` | the message, wrapped and never cut | retry, remove |
| `.cancelled` | the detail or “Cancelled” | retry, remove |

- `progress` runs from 0 to 1 and is held to that range. `nil`, or a value that isn't finite, means the
  amount done isn't known: the bar slides and no percentage is shown.
- A button appears only when the app gave its action. Its place is kept in rows that don't offer it,
  so titles and bars end at one edge.
- A row keeps its height from state to state; only a detail or message that wraps makes it taller.
- A title that doesn't fit is shortened in the middle and shows in full in its help tag.
- The list is one card, as tall as its rows. Put it in a `ScrollView` when there can be many.
  `emptyMessage` is shown when there are none.
