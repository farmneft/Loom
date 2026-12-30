use super::{find, frame::Writer, input::*, interaction::scalar};
use crate::scroll::SwipeMotionObject;
use loom_runtime::{
    controls::{
        Point,
        actions::Tap,
        batch::{Change, Input as Control, TimedInput},
        reveal::{RowIcon, RowState},
        row_wheel::RowWheelEvent,
        swipe::{Held, HeldKind, Report},
        swipe_wheel::EventPhase,
    },
    identity::InstanceId,
    layout::tree::Kind,
    page::{Page, Scroll, Snapshot},
    session::{Input, Session},
};

pub(super) struct Call {
    row: (InstanceId, u32),
    reply: Reply,
}

enum Reply {
    Drag(Report),
    Swipe(i32),
}

fn place(session: &Session<'_>, instance: u32) -> Option<(InstanceId, u32)> {
    session.instances().get(instance as usize).map(|i| (i.identity, i.node.0))
}

pub(super) fn call(session: &Session<'_>, change: &Change) -> Option<Call> {
    let (instance, reply) = match *change {
        Change::SwipeDrag { instance, report } => (instance, Reply::Drag(report)),
        Change::Swipe { instance, direction, .. } => (instance, Reply::Swipe(direction)),
        _ => return None,
    };
    Some(Call { row: place(session, instance)?, reply })
}

pub(super) struct KeyCall {
    control: (InstanceId, u32),
    does: KeyAct,
}

enum KeyAct {
    Press,
    Pick(i64),
    Adjust(bool),
}

pub(super) fn key_call(session: &Session<'_>, change: &Change) -> Option<KeyCall> {
    let (instance, does) = match *change {
        Change::Activate { instance, .. } => (instance, KeyAct::Press),
        Change::Pick { instance, index } => (instance, KeyAct::Pick(index.try_into().ok()?)),
        Change::Adjust { instance, direction } => (instance, KeyAct::Adjust(direction > 0)),
        _ => return None,
    };
    Some(KeyCall { control: place(session, instance)?, does })
}

pub(super) fn without_argument(control: (InstanceId, u32)) -> KeyCall {
    KeyCall { control, does: KeyAct::Press }
}

pub(super) fn write_keys(w: &mut Writer, calls: Vec<KeyCall>) -> Option<()> {
    w.count(calls.len())?;
    for KeyCall { control, does } in calls {
        w.open(3)?;
        w.place(control)?;
        match does {
            KeyAct::Press => w.byte(0)?,
            KeyAct::Pick(index) => w.whole(index)?,
            KeyAct::Adjust(up) => w.flag(up)?,
        }
    }
    Some(())
}

impl Writer {
    fn open(&mut self, count: usize) -> Option<()> {
        self.byte(6)?;
        self.count(count)
    }

    fn whole(&mut self, n: i64) -> Option<()> {
        self.byte(3)?;
        self.put(&n.to_le_bytes())
    }

    fn real(&mut self, n: f64) -> Option<()> {
        self.byte(4)?;
        self.floats(&[n])
    }

    fn flag(&mut self, on: bool) -> Option<()> {
        self.byte(if on { 2 } else { 1 })
    }

    fn place(&mut self, (identity, node): (InstanceId, u32)) -> Option<()> {
        self.whole(identity.0 as i64)?;
        self.whole(node.into())
    }

    fn samples(&mut self, samples: &[(f64, f64)]) -> Option<()> {
        self.open(samples.len() * 2)?;
        samples.iter().try_for_each(|&(time, x)| {
            self.real(time)?;
            self.real(x)
        })
    }
}

pub(super) fn write(w: &mut Writer, session: &Session<'_>, rows: Vec<RowState>, held: Option<Held>, calls: Vec<Call>) -> Option<()> {
    let rows = rows
        .into_iter()
        .filter_map(|row| {
            let instance = session.instances().iter().find(|i| i.identity == row.identity)?;
            Some((instance.node.0, row))
        })
        .collect::<Vec<_>>();
    w.count(3)?;
    w.open(rows.len())?;
    for (node, row) in rows {
        w.open(15)?;
        w.place((row.identity, node))?;
        w.flag(row.active)?;
        w.flag(row.rtl)?;
        w.real(row.direction)?;
        w.real(row.time)?;
        let motion = SwipeMotionObject::keep(row.motion, Some(row.sides));
        w.whole(motion.id as i64)?;
        w.flag(row.awaits_update)?;
        w.flag(row.delivered)?;
        w.flag(row.tracking)?;
        w.whole(row.pressed.map_or(-1, |index| index as i64))?;
        w.flag(row.highlighted)?;
        match row.deadline {
            Some(time) => w.real(time)?,
            None => w.byte(0)?,
        }
        w.samples(&row.samples)?;
        w.flag(row.needs_icons)?;
    }
    match held.and_then(|held| Some((place(session, held.instance)?, held))) {
        Some((at, held)) => {
            w.open(5)?;
            w.whole(match held.kind {
                HeldKind::Row => 0,
                HeldKind::Drag => 1,
                HeldKind::View => 2,
            })?;
            w.place(at)?;
            w.real(held.moved)?;
            w.samples(&held.samples)?;
        }
        None => w.open(0)?,
    }
    w.open(calls.len())?;
    for Call { row, reply } in calls {
        w.open(3)?;
        w.place(row)?;
        match reply {
            Reply::Drag(report) => {
                w.open(4)?;
                w.byte(5)?;
                w.string(report.phase)?;
                w.real(report.progress)?;
                w.real(report.translation)?;
                w.real(report.velocity)?;
            }
            Reply::Swipe(direction) => w.whole(direction.into())?,
        }
    }
    Some(())
}

pub(super) fn read(row: Input<'_>) -> Option<RowState> {
    let &[
        Input::Int(identity),
        Input::Int(_),
        Input::Bool(active),
        Input::Bool(rtl),
        direction,
        time,
        Input::Int(motion),
        Input::Bool(awaits_update),
        Input::Bool(delivered),
        Input::Bool(tracking),
        Input::Int(pressed),
        Input::Bool(highlighted),
        deadline,
        Input::List(samples),
        Input::List(icons),
    ] = list(row)?
    else {
        return None;
    };
    let object = find::<SwipeMotionObject>(motion as u64)?;
    let motion = object.motion.lock().ok()?.clone();
    Some(RowState {
        identity: InstanceId(identity as u64),
        sides: object.sides.clone()?,
        active,
        rtl,
        direction: scalar(direction)?,
        time: scalar(time)?,
        motion,
        awaits_update,
        delivered,
        tracking,
        pressed: usize::try_from(pressed).ok(),
        highlighted,
        deadline: match deadline {
            Input::Null => None,
            time => Some(scalar(time)?),
        },
        samples: samples
            .chunks_exact(2)
            .map(|pair| Some((scalar(pair[0])?, scalar(pair[1])?)))
            .collect::<Option<Vec<_>>>()?,
        icons: icons.iter().map(|&row| icon(row)).collect::<Option<Vec<_>>>()?,
        needs_icons: false,
    })
}

fn icon(row: Input<'_>) -> Option<Option<RowIcon>> {
    if matches!(row, Input::Null) {
        return Some(None);
    }
    let &[Input::Text(name), width, height, offset, Input::Bool(flipped)] = list(row)? else {
        return None;
    };
    let size = loom_motion::Size { width: scalar(width)?, height: scalar(height)? };
    Some(Some(RowIcon { name: name.into(), size, offset: scalar(offset)?, flipped }))
}

pub(super) fn wheel(page: &mut Page<'_>, event: &[Input<'_>], slide: Option<(u32, f64)>) -> Option<u8> {
    let &[
        x,
        y,
        dx,
        dy,
        phase,
        momentum,
        Input::Bool(horizontal_start),
        Input::Bool(inverted),
        Input::Bool(trailing),
        Input::Bool(leading),
        sampled,
    ] = event
    else {
        return None;
    };
    let point = match x {
        Input::Null => None,
        x => Some(Point { x: scalar(x)?, y: scalar(y)? }),
    };
    let answer = page.wheel_rows(RowWheelEvent {
        point,
        delta: Point { x: scalar(dx)?, y: scalar(dy)? },
        phase: EventPhase(integer(phase)?),
        momentum: EventPhase(integer(momentum)?),
        horizontal_start,
        inverted,
        refused: [trailing, leading],
        sampled: scalar(sampled)?,
    }, slide.map(|(instance, distance)| Scroll { instance, distance })).ok()?;
    let flags = [answer.used, answer.turns, answer.claims, answer.starts, answer.holds, answer.replays, answer.rests];
    Some(flags.into_iter().enumerate().fold(0, |bits, (at, on)| bits | u8::from(on) << at))
}

pub(super) fn write_settles(w: &mut Writer, page: Snapshot<'_, '_>, rows: Vec<loom_runtime::display::RowSettling>) -> Option<()> {
    for row in rows {
        w.floats(&[row.start, row.duration])?;
        w.count(row.offsets.len())?;
        w.floats(&row.offsets)?;
        let layout = page.layout;
        let media: Vec<_> = page.session.instances().iter().enumerate().filter(|(i, item)| {
            item.kind == Kind::Media as u8 && layout.element(*i).is_some_and(|e| e == row.element || layout.is_inside(e, row.element))
        }).map(|(_, item)| item.identity.0).collect();
        w.count(media.len())?;
        for identity in media {
            w.u64(identity)?;
        }
    }
    Some(())
}

pub(super) fn give_icons(live: &mut super::LivePage, icons: &[Input<'_>]) -> Option<()> {
    let icons = icons.iter().map(|&row| icon(row)).collect::<Option<Vec<_>>>()?;
    live.page.give_row_icons(icons, &mut live.metrics).ok()?;
    Some(())
}

/// The row events of a host that scrolls its lists itself, sent the way a press is: the wheel,
/// closing the rows and the host's icons. The answer is what the wheel was taken for and the rows
/// as they are then, so the host asks nothing after it.
pub(super) fn input(live: &mut super::LivePage, event: &[Input<'_>], now: f64) -> Option<Vec<u8>> {
    let mut taken = 0;
    match *event {
        [Input::Int(26), ref wheel_event @ .., scroll, distance] => {
            let slide = super::interaction::slide(scroll, distance)?;
            taken = wheel(&mut live.page, wheel_event, slide)?;
            if taken & 2 != 0 {
                step_rows(live, now)?;
            }
        }
        [Input::Int(27), Input::Bool(animated), Input::Bool(drops)] => close_rows(live, now, animated, drops)?,
        [Input::Int(28), Input::List(icons)] => give_icons(live, icons)?,
        _ => return None,
    }
    let mut w = Writer(Vec::new());
    w.byte(taken)?;
    write_rows(&mut w, &mut live.page)?;
    Some(w.0)
}

/// The open row, its buttons that wait for the host's icons, and the way of the rows that the host plays.
pub(super) fn write_rows(w: &mut Writer, page: &mut Page<'_>) -> Option<()> {
    if let Some((row, name)) = page.open_row() {
        w.byte(1 | u8::from(row.is_active) << 1 | u8::from(row.is_open) << 2 | u8::from(row.is_tracked) << 3 | u8::from(row.clicks) << 4 | u8::from(row.has_edge) << 5)?;
        w.string(&name)?;
    } else {
        w.byte(0)?;
    }
    let buttons = page.buttons_without_icons();
    w.count(buttons.len())?;
    for button in buttons {
        w.string(&button.id)?;
        w.floats(&button.color)?;
        w.floats(&[button.icon_side])?;
    }
    let rows = page.settling_rows();
    w.count(rows.len())?;
    if !rows.is_empty() {
        write_settles(w, page.snapshot().ok()?, rows)?;
    }
    Some(())
}

pub(super) fn step_rows(live: &mut super::LivePage, now: f64) -> Option<()> {
    let steps = live.page.take_row_steps();
    let inputs: Vec<_> = steps.into_iter().map(|step| TimedInput { time: now, event: Control::StepRow(step) }).collect();
    step(live, now, &inputs)
}

pub(super) fn close_rows(live: &mut super::LivePage, now: f64, animated: bool, drops: bool) -> Option<()> {
    step(live, now, &[TimedInput { time: now, event: Control::CloseRows { animated, drops } }])?;
    if drops {
        live.page.drop_row_wheel();
    }
    Some(())
}

fn step(live: &mut super::LivePage, now: f64, inputs: &[TimedInput<'_>]) -> Option<()> {
    let surface = super::Surface { now, ..live.surface };
    live.page.step_inputs(&[], inputs, surface, &mut live.metrics, |_, _, _| Tap::default()).ok()?;
    live.surface = surface;
    Some(())
}

#[cfg(test)]
mod tests {
    use super::super::stage::{Reply, Stage};
    use loom_runtime::session::Input::*;

    const PAGE: &str = r##"
        ZStack(alignment: .topLeading) {
            Rect().fill(.card).frame(width: 200, height: 62)
                .reveal(leading: [["id": "read", "title": "Read"]], trailing: [["id": "pin", "title": "Pin"], ["id": "archive", "title": "Archive", "fill": true]]) { emit("reveal", action) }.id("row")
        }.fillWidth().fillHeight()
    "##;
    const BEGAN: i64 = 1;
    const CHANGED: i64 = 4;
    const ENDED: i64 = 8;

    /// The test's host: the page, and what its last answer told about the swiped rows.
    struct Row(Stage, Told);

    #[derive(Default)]
    struct Told {
        rows: u8,
        buttons: usize,
        settles: Vec<u8>,
    }

    impl Told {
        fn read(tail: &[u8]) -> Self {
            let mut reply = Reply(tail);
            let rows = reply.byte();
            if rows != 0 {
                let name = reply.count();
                reply.0.split_off(..name).unwrap();
            }
            let buttons = reply.count();
            for _ in 0..buttons {
                let name = reply.count();
                reply.0.split_off(..name + 40).unwrap();
            }
            Self { rows, buttons, settles: reply.0.to_vec() }
        }
    }

    impl Row {
        fn open() -> Self {
            Self::new(PAGE)
        }

        fn new(page: &str) -> Self {
            Self(Stage::ready(page), Told::default())
        }

        /// One event, sent the way a press is: the flags of the answer, what the page emitted and its tail.
        fn input(&mut self, event: &[loom_runtime::session::Input<'_>]) -> (u8, Vec<String>, Vec<u8>) {
            let data = self.0.ask(&[Text("pointer"), List(event), Double(0.), Double(0.), Int(0), Double(self.0.time), Bool(false), Double(0.), Double(0.)]);
            let mut reply = Reply(&data);
            let emitted = reply.emitted();
            reply.byte();
            let flags = reply.byte();
            let cursor = reply.count();
            reply.0.split_off(..cursor).unwrap();
            reply.number();
            (flags, emitted, reply.0.to_vec())
        }

        fn rows_input(&mut self, event: &[loom_runtime::session::Input<'_>]) -> (u8, Vec<String>) {
            let (_, emitted, tail) = self.input(event);
            // The click of an armed row is told once.
            let clicked = self.1.rows & 16;
            self.1 = Told::read(&tail[1..]);
            self.1.rows |= clicked;
            (tail[0], emitted)
        }

        fn wheel_at(&mut self, y: f64, dx: f64, dy: f64, phase: i64, momentum: i64, sampled: f64) -> (u8, Vec<String>) {
            self.rows_input(&[Int(26), Double(100.), Double(y), Double(dx), Double(dy), Int(phase), Int(momentum), Bool(false), Bool(true), Bool(false), Bool(false), Double(sampled), Null, Double(0.)])
        }

        fn wheel(&mut self, dx: f64, dy: f64, phase: i64, momentum: i64) -> (u8, Vec<String>) {
            self.0.time += 0.016;
            self.wheel_at(31., dx, dy, phase, momentum, self.0.time)
        }

        fn close(&mut self, animated: bool, drops: bool) -> Vec<String> {
            self.rows_input(&[Int(27), Bool(animated), Bool(drops)]).1
        }

        /// A picture as the Mac takes it, and the rows that its motion record tells.
        fn draw(&mut self, time: f64) {
            self.0.time = time;
            let mut surface = self.0.surface();
            surface[5] = Int(16 | if self.0.reduces_motion { 4 } else { 0 });
            self.0.ask(&[Text("render"), List(&surface), List(&[])]);
            let answer = crate::page::motion(self.0.id);
            let bytes = crate::find::<Vec<u8>>(answer.id).unwrap().to_vec();
            assert!(crate::free(answer.id));
            let mut reply = Reply(&bytes[17..]);
            if reply.0.len() >= 8 && reply.count() == u32::MAX as usize - 3 {
                let length = reply.count();
                self.1 = Told::read(&reply.0[..length]);
            }
        }

        fn shown(&self) -> u8 {
            self.1.rows
        }

        fn swipe(&mut self, distance: f64) -> Vec<String> {
            self.wheel(0., 0., BEGAN, 0);
            for _ in 0..10 {
                self.wheel(distance / 10., 0., CHANGED, 0);
                self.0.time += 0.05;
            }
            self.wheel(0., 0., ENDED, 0).1
        }
    }

    #[test]
    fn the_speed_of_a_swipe_is_taken_from_the_clock_of_its_events() {
        // The same short way, told as a flick and as a slow pull: only the flick opens the row.
        for (step, open) in [(0.016, 4), (0.2, 0)] {
            let mut row = Row::open();
            let mut emitted = Vec::new();
            for (at, (dx, phase)) in [(0., BEGAN), (-10., CHANGED), (-20., CHANGED), (-20., CHANGED), (0., ENDED)].into_iter().enumerate() {
                row.0.time += 0.3;
                let sampled = 100. + at as f64 * step;
                emitted.extend(row.wheel_at(31., dx, 0., phase, 0, sampled).1);
            }
            assert!(emitted.is_empty(), "{emitted:?}");
            assert_eq!(row.shown() & 4, open, "{step}");
        }
    }

    #[test]
    fn closing_the_rows_cancels_a_drag_of_the_apps_own() {
        let mut row = Row::new(&PAGE.replace(r#".reveal(leading: [["id": "read", "title": "Read"]], trailing: [["id": "pin", "title": "Pin"], ["id": "archive", "title": "Archive", "fill": true]]) { emit("reveal", action) }"#, r#".onSwipeDrag(trailing: true) { emit("drag", phase) }"#));
        row.wheel(0., 0., BEGAN, 0);
        row.wheel(-20., 0., CHANGED, 0);
        assert_eq!(row.wheel(-20., 0., CHANGED, 0).1, ["drag changed"]);
        assert_eq!(row.shown(), 0);
        row.0.time += 0.016;
        assert_eq!(row.close(true, false), ["drag cancelled"]);
    }

    #[test]
    fn a_row_that_closes_at_once_is_painted_back_in_its_place() {
        // Under Reduce Motion the lift ends the swipe in the same step, with no frame on the row's way back.
        let mut row = Row::open();
        row.0.reduces_motion = true;
        row.0.draw(row.0.time, &[]);
        row.0.page(|live| {
            live.surface.renders_frames = false;
            live.page.set_exits(loom_runtime::display::Exits::Hosted);
        });
        crate::page::motion_tests::hosted(row.0.id);
        row.swipe(-130.);
        assert!(crate::mac_display::painted_shifts(row.0.id).contains(&-130.));
        // Back to two points from the place, and let go.
        row.wheel(0., 0., BEGAN, 0);
        row.wheel(64., 0., CHANGED, 0);
        row.0.time += 0.05;
        row.wheel(64., 0., CHANGED, 0);
        assert!(crate::mac_display::painted_shifts(row.0.id).contains(&-2.));
        row.0.time += 0.05;
        row.wheel(0., 0., ENDED, 0);
        assert_eq!(row.shown(), 0);
        assert_eq!(crate::mac_display::painted_shifts(row.0.id), Vec::<f64>::new());
    }

    #[test]
    fn a_finger_that_pauses_hands_the_springs_to_the_host_until_it_moves_again() {
        let mut row = Row::open();
        row.0.page(|live| {
            live.surface.renders_frames = false;
            live.page.set_exits(loom_runtime::display::Exits::Hosted);
        });
        crate::page::motion_tests::hosted(row.0.id);
        let motion = |row: &Row| {
            let answer = crate::page::motion(row.0.id);
            let bytes = crate::find::<Vec<u8>>(answer.id).unwrap().to_vec();
            assert!(crate::free(answer.id));
            (bytes[0] & 1, f64::from_le_bytes(bytes[1..9].try_into().unwrap()))
        };
        row.wheel(0., 0., BEGAN, 0);
        for _ in 0..6 {
            row.wheel(-20., 0., CHANGED, 0);
            assert!(crate::mac_display::painted_tracks(row.0.id).is_empty(), "no keyframes while events stream");
        }
        // No frames while the finger is down: the page asks to be drawn once, when the finger has paused.
        let (moving, due) = motion(&row);
        assert_eq!(moving, 0);
        assert!(due > row.0.time && due < row.0.time + 0.1, "{due} {}", row.0.time);
        row.draw(due + 0.001);
        let tracks = crate::mac_display::painted_tracks(row.0.id);
        assert!(tracks.contains(&1), "the springs of the buttons run in the host: {tracks:?}");
        assert_eq!(motion(&row).0, 0);
        row.wheel(-2., 0., CHANGED, 0);
        assert!(crate::mac_display::painted_tracks(row.0.id).is_empty(), "the next event takes the layers back");
        assert_eq!(row.shown() & 8, 8);
    }

    #[test]
    fn the_surface_of_a_flattened_row_is_painted_below_it_and_follows_it() {
        let mut row = Row::new(r##"
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) { Text("Channel").margin(leading: 70, top: 10) }.frame(width: 200, height: 62)
                    .reveal(trailing: [["id": "pin", "title": "Pin"]], trailingInset: 1, surface: "#e5e5ea") { }.id("row")
            }.fillWidth().fillHeight()
        "##);
        row.wheel(0., 0., BEGAN, 0);
        row.wheel(-20., 0., CHANGED, 0);
        row.wheel(-21., 0., CHANGED, 0);
        let painted = |row: &Row| crate::mac_display::painted_order(row.0.id);
        let grey = |color: [f64; 4]| (color[0] - 229. / 255.).abs() < 0.01 && (color[2] - 234. / 255.).abs() < 0.01;
        let nodes = painted(&row);
        let surface = nodes.iter().position(|node| grey(node.1)).expect("the surface is painted");
        let content = nodes.iter().position(|node| node.0 == 9).expect("the text of the row");
        assert!(surface < content, "{nodes:?}");
        // Inset by three points under the row, both went the same 41 points.
        assert_eq!([nodes[surface].2, nodes[content].2], [3. - 41., 70. - 41.]);
        row.close(false, false);
        row.draw(row.0.time + 0.1);
        assert!(painted(&row).iter().all(|node| !grey(node.1)), "{:?}", painted(&row));
    }

    #[test]
    fn a_swipe_of_another_row_closes_the_open_one() {
        let two = PAGE.replace("ZStack(alignment: .topLeading) {", "ZStack(alignment: .topLeading) { VStack(alignment: .leading, spacing: 0) {")
            .replace(r#".id("row")"#, r#".id("row")
            Rect().fill(.card).frame(width: 200, height: 62).reveal(trailing: [["id": "pin"]]) { emit("reveal", action) } }"#);
        let mut row = Row::new(&two);
        let rows = |row: &Row| row.0.page(|live| live.page.swiped_rows().iter().map(|r| r.motion.body().target).collect::<Vec<_>>());
        let swipe = |row: &mut Row, y: f64, step: f64| {
            for (dx, phase) in [(0., BEGAN), (step, CHANGED), (step, CHANGED), (step, CHANGED), (0., ENDED)] {
                row.0.time += 0.05;
                row.wheel_at(y, dx, 0., phase, 0, row.0.time);
            }
        };
        swipe(&mut row, 31., -36.);
        assert_eq!(rows(&row).len(), 1);
        assert!(rows(&row)[0] != 0.);
        swipe(&mut row, 93., -20.);
        let targets = rows(&row);
        assert_eq!(targets.len(), 2, "the open row closes with its way instead of being dropped: {targets:?}");
        assert_eq!(targets.iter().filter(|&&target| target == 0.).count(), 1, "{targets:?}");
        row.0.time += 5.;
        row.draw(row.0.time);
        assert_eq!(rows(&row).len(), 1);
    }

    #[test]
    fn an_open_row_says_whether_it_starts_swipes_at_its_sides_only() {
        for (page, edged) in [(PAGE.to_owned(), 0), (PAGE.replace("]) { emit", "], edge: 150) { emit"), 32)] {
            let mut row = Row::new(&page);
            row.swipe(-130.);
            assert_eq!(row.shown() & 39, 1 | 2 | 4 | edged);
        }
    }

    #[test]
    fn a_wheel_swipe_opens_the_row_and_its_momentum_is_swallowed() {
        let mut row = Row::open();
        assert_eq!(row.shown(), 0);
        assert_eq!(row.wheel(0., 0., BEGAN, 0).0, 1 | 16);
        assert_eq!(row.wheel(-30., 0., CHANGED, 0).0, 1 | 2 | 4 | 8);
        assert_eq!(row.shown() & 15, 1 | 2 | 4 | 8);
        for _ in 0..4 {
            row.0.time += 0.05;
            row.wheel(-25., 0., CHANGED, 0);
        }
        row.0.time += 0.2;
        assert!(row.wheel(0., 0., ENDED, 0).1.is_empty());
        assert_eq!(row.shown() & 15, 1 | 2 | 4);
        assert_eq!(row.wheel(-20., 0., 0, BEGAN).0 & 3, 1);
    }

    #[test]
    fn a_vertical_swipe_is_left_to_the_list_and_closes_the_open_row() {
        let mut row = Row::open();
        assert_eq!(row.wheel(0., -12., BEGAN, 0).0 & 3, 0);
        row.swipe(-130.);
        assert_eq!(row.shown() & 7, 1 | 2 | 4);
        row.0.time += 1.;
        assert_eq!(row.wheel(0., -12., BEGAN, 0).0, 2);
        assert_eq!(row.shown() & 4, 0);
    }

    #[test]
    fn a_full_swipe_runs_the_first_action_and_clicks() {
        let mut row = Row::open();
        row.wheel(0., 0., BEGAN, 0);
        for _ in 0..8 {
            row.0.time += 0.05;
            row.wheel(-30., 0., CHANGED, 0);
        }
        assert_eq!(row.shown() & 16, 16);
        row.0.time += 0.2;
        assert_eq!(row.wheel(0., 0., ENDED, 0).1, ["reveal archive"]);
    }

    #[test]
    fn an_open_row_paints_its_titles_for_the_mac() {
        let mut row = Row::open();
        row.swipe(-130.);
        let painted = crate::mac_display::painted_names(row.0.id);
        for (kind, name) in [(9, "Pin"), (9, "Archive")] {
            assert!(painted.contains(&(kind, name.to_owned())), "{name} {painted:?}");
        }
    }

    #[test]
    fn a_click_on_a_button_of_the_open_row_runs_it() {
        let mut row = Row::open();
        row.swipe(-130.);
        row.0.time += 2.;
        row.draw(row.0.time);
        let press = |row: &mut Row, y| row.input(&[Int(29), Double(110.), Double(y), Int(1), Null, Double(0.)]).0;
        // While a field has the keyboard, only a press on the open row is the page's, and the field keeps it.
        assert_eq!(press(&mut row, 150.) & 5, 0);
        assert_eq!(row.shown() & 4, 4);
        assert_eq!(press(&mut row, 31.) & 5, 4);
        assert_eq!(row.0.release([110., 31.]), ["reveal pin"]);
    }

    #[test]
    fn a_let_go_row_is_handed_to_the_host_once_and_asks_for_no_frames() {
        let mut row = Row::open();
        // As on a Mac: the window draws no frames of its own, and the host plays the loops.
        row.0.page(|live| {
            live.surface.renders_frames = false;
            live.page.set_exits(loom_runtime::display::Exits::Hosted);
        });
        crate::page::motion_tests::hosted(row.0.id);
        row.swipe(-60.);
        let motion = || {
            let answer = crate::page::motion(row.0.id);
            let bytes = crate::find::<Vec<u8>>(answer.id).unwrap().to_vec();
            assert!(crate::free(answer.id));
            (bytes[0] & 1, f64::from_le_bytes(bytes[1..9].try_into().unwrap()), bytes[0] >> 7)
        };
        let (moving, due, cleans_up) = motion();
        assert_eq!((moving, cleans_up), (0, 1), "{due}");
        assert!(due > row.0.time + 0.2 && due < row.0.time + 5.);
        let tracks = crate::mac_display::painted_tracks(row.0.id);
        for path in [0, 5, 20, 21] {
            assert!(tracks.contains(&path), "{path} {tracks:?}");
        }
        row.draw(due + 0.01);
        assert!(crate::mac_display::painted_tracks(row.0.id).is_empty());
        assert_eq!(row.shown() & 15, 1 | 2 | 4);
    }

    #[test]
    fn a_new_swipe_takes_a_settling_row_from_where_it_is_now() {
        let mut row = Row::open();
        row.swipe(-60.);
        let shown = |row: &Row| row.0.page(|live| live.page.swiped_rows()[0].motion.body().value);
        let lifted = shown(&row);
        row.0.time += 0.1;
        row.wheel(0., 0., BEGAN, 0);
        row.wheel(-1., 0., CHANGED, 0);
        let taken = shown(&row);
        assert!(taken > lifted + 10., "{lifted} {taken}");
    }

    #[test]
    fn a_live_view_in_the_row_is_told_the_way_the_row_settles() {
        let mut row = Row::new(&PAGE.replace("Rect().fill(.card).frame(width: 200, height: 62)", r#"ZStack { Media("clip").frame(width: 20, height: 20) }.frame(width: 200, height: 62)"#));
        row.0.page(|live| {
            live.surface.renders_frames = false;
            live.page.set_exits(loom_runtime::display::Exits::Hosted);
        });
        crate::page::motion_tests::hosted(row.0.id);
        row.swipe(-60.);
        let (rows, bytes) = row.1.settles.split_at(4);
        assert_eq!(rows, 1_u32.to_le_bytes());
        let number = |at: usize| f64::from_le_bytes(bytes[at..at + 8].try_into().unwrap());
        let count = u32::from_le_bytes(bytes[16..20].try_into().unwrap()) as usize;
        let media = u32::from_le_bytes(bytes[20 + 8 * count..24 + 8 * count].try_into().unwrap());
        assert!(number(8) > 0.2 && count > 24, "{} {count}", number(8));
        assert!(number(20).abs() > 10. && number(12 + 8 * count).abs() < 0.5);
        assert_eq!(media, 1);
    }

    #[test]
    fn the_host_icons_take_the_place_of_the_named_ones() {
        let mut row = Row::open();
        row.swipe(-130.);
        assert_eq!(row.1.buttons, 2);
        row.rows_input(&[Int(28), List(&[List(&[Text("swipe:1:pin"), Double(40.), Double(40.), Double(0.), Bool(false)]), Null])]);
        assert_eq!(row.1.buttons, 0);
        row.draw(row.0.time);
        assert!(crate::mac_display::painted_names(row.0.id).contains(&(10, "swipe:1:pin".to_owned())));
    }

    #[test]
    fn a_pressed_button_fades_its_shade_in() {
        let mut row = Row::open();
        row.0.page(|live| {
            live.surface.renders_frames = false;
            live.page.set_exits(loom_runtime::display::Exits::Hosted);
        });
        crate::page::motion_tests::hosted(row.0.id);
        row.swipe(-130.);
        row.draw(row.0.time + 3.);
        assert!(crate::mac_display::painted_tracks(row.0.id).is_empty());
        row.0.press([110., 31.]);
        row.0.page(|live| {
            live.surface.renders_frames = false;
            live.page.set_exits(loom_runtime::display::Exits::Hosted);
        });
        crate::page::motion_tests::hosted(row.0.id);
        row.draw(row.0.time);
        assert_eq!(crate::mac_display::painted_tracks(row.0.id), [0]);
    }

    #[test]
    fn closing_from_the_host_ends_the_row() {
        let mut row = Row::open();
        row.swipe(-130.);
        row.close(true, false);
        assert_eq!(row.shown() & 7, 1 | 2);
        row.close(false, true);
        assert_eq!(row.shown(), 0);
    }
}
