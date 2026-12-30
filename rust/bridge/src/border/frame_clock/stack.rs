use super::guard;
use crate::border::lend_mut;
use loom_motion::pages::{PageMetrics, StageGeometry, SwipeBackPlan};
use loom_motion::stack::{Change, Command, Departure, Plan, Push, Showing, Stack, Style};
use std::{
    collections::HashMap,
    sync::{LazyLock, Mutex, MutexGuard},
};

#[derive(Default)]
struct Stacks {
    last: u64,
    open: HashMap<u64, Stack>,
}

fn stacks() -> MutexGuard<'static, Stacks> {
    static STACKS: LazyLock<Mutex<Stacks>> = LazyLock::new(Default::default);
    STACKS.lock().unwrap_or_else(|e| e.into_inner())
}

fn with<T: Default>(stack: u64, work: impl FnOnce(&mut Stack) -> T) -> T {
    stacks().open.get_mut(&stack).map(work).unwrap_or_default()
}

fn open(root: u64) -> u64 {
    let mut stacks = stacks();
    stacks.last += 1;
    let id = stacks.last;
    stacks.open.insert(id, Stack::new(root));
    id
}

#[repr(C)]
#[derive(Clone, Copy)]
struct CommandInput {
    screen: u64,
    other: u64,
    index: isize,
    flags: u32,
    kind: u8,
    style: u8,
}

impl CommandInput {
    fn command(self) -> Option<Command> {
        let flag = |bit: u32| self.flags & (1 << bit) != 0;
        let (screen, other, index) = (self.screen, self.other, self.index);
        let found = usize::try_from(index).ok();
        let style = Style::from(self.style);
        Some(match self.kind {
            0 => Command::Root(screen),
            1 => Command::Insert(screen, index),
            2 => Command::Drop(screen),
            3 => Command::Clear,
            4 => Command::Lock(flag(0)),
            5 => Command::Push(
                screen,
                other,
                Push {
                    animated: flag(0),
                    clears: flag(1),
                    shows_default: flag(2),
                    immediate: flag(3),
                    always: flag(4),
                    primary: flag(5),
                    main: flag(6),
                    requested: flag(7).then_some(style),
                },
            ),
            6 => Command::Back {
                style,
                animated: flag(0),
                default_empty: other,
                main: flag(6),
                always: flag(4),
                forced: flag(1),
            },
            7 => Command::Index {
                index: flag(0).then_some(index),
                empty: other,
            },
            8 => Command::Empty {
                empty: other,
                animated: flag(0),
            },
            9 => Command::Close {
                empty: other,
                animated: flag(0),
            },
            10 => Command::Remove {
                screen,
                empty: other,
                up_next: flag(0),
            },
            11 => Command::Through(found),
            _ => return None,
        })
    }
}

#[repr(C)]
#[derive(Default)]
struct OutcomeOutput {
    show: u64,
    drop_after: u64,
    style: u8,
    release: u8,
    answer: u8,
}

const ABORTS_SWIPE: u8 = 1;
const REMOVES_PREVIOUS: u8 = 2;

fn command(stack: u64, input: CommandInput) -> OutcomeOutput {
    match input.kind {
        12 => showing(input),
        13..=17 => turn(stack, input),
        _ => edit(stack, input),
    }
}

fn edit(stack: u64, input: CommandInput) -> OutcomeOutput {
    let Some(command) = input.command() else {
        return OutcomeOutput::default();
    };
    with(stack, |stack| {
        let outcome = stack.apply(command);
        OutcomeOutput {
            show: outcome.show,
            drop_after: outcome.drop_after,
            style: outcome.style as u8,
            release: outcome.release as u8,
            answer: outcome.empty_back.into(),
        }
    })
}

fn showing(input: CommandInput) -> OutcomeOutput {
    let flag = |bit: u32| input.flags & (1 << bit) != 0;
    let shown = Stack::showing(Showing {
        requested: Style::from(input.style),
        attached: flag(0),
        swiping: flag(1),
        leaves: flag(2),
        keeps: flag(3),
    });
    let mut answer = 0;
    if shown.aborts_swipe {
        answer |= ABORTS_SWIPE;
    }
    if shown.removes_previous {
        answer |= REMOVES_PREVIOUS;
    }
    OutcomeOutput {
        style: shown.style as u8,
        answer,
        ..OutcomeOutput::default()
    }
}

fn turn(stack: u64, input: CommandInput) -> OutcomeOutput {
    let flag = |bit: u32| input.flags & (1 << bit) != 0;
    let turn = input.screen;
    let answer = with(stack, |stack| match input.kind {
        13 => {
            stack.commit(turn);
            0
        }
        14 => stack.is_current(turn).into(),
        15 => {
            stack.unlock(turn);
            0
        }
        16 => stack.has_left(turn).into(),
        _ => match stack.depart(turn, flag(0), flag(1), flag(2)) {
            Departure::Release => 0,
            Departure::Detach => 1,
            Departure::Stay => 2,
        },
    });
    OutcomeOutput {
        answer,
        ..OutcomeOutput::default()
    }
}

fn read(stack: u64, out: Option<&mut [u64]>) -> usize {
    with(stack, |stack| {
        let screens = stack.screens();
        let length = screens.len() + 2;
        if let Some(out) = out.and_then(|out| out.get_mut(..length)) {
            out[0] = stack.displayed();
            out[1] = stack.locked().into();
            out[2..].copy_from_slice(screens);
        }
        length
    })
}

#[repr(C)]
struct PageInput {
    keep: f64,
    inset: f64,
    full: bool,
}

impl From<PageInput> for PageMetrics {
    fn from(page: PageInput) -> Self {
        Self {
            keep_left: page.keep,
            inset_left: page.inset,
            full_slide: page.full,
            ..Self::default()
        }
    }
}

#[repr(C)]
struct StageInput {
    width: f64,
    exit_x: f64,
    leading: f64,
    trailing: f64,
    depth: f64,
}

impl From<StageInput> for StageGeometry {
    fn from(stage: StageInput) -> Self {
        Self {
            width: stage.width,
            exit_x: stage.exit_x,
            leading: stage.leading,
            trailing: stage.trailing,
            depth: stage.depth,
        }
    }
}

fn given(value: f64) -> Option<f64> {
    (!value.is_nan()).then_some(value)
}

#[repr(C)]
struct ChangeInput {
    stage: StageInput,
    incoming: PageInput,
    outgoing: PageInput,
    base: f64,
    section: f64,
    shift: f64,
    from: f64,
    finger: f64,
    push: bool,
    attached: bool,
}

#[repr(C)]
#[derive(Default)]
struct PlanOutput {
    turn: u64,
    incoming_from: f64,
    incoming_to: f64,
    outgoing_from: f64,
    outgoing_to: f64,
    duration: f64,
    fade_duration: f64,
    incoming_backdrop: f32,
    outgoing_backdrop: f32,
    alpha: f32,
    fades_incoming: bool,
    parks_first: bool,
}

fn plan(stack: u64, screen: u64, input: ChangeInput) -> PlanOutput {
    let finger = given(input.finger);
    let plan = Plan::new(
        input.stage.into(),
        Change {
            push: input.push,
            interactive: finger.is_some(),
            attached: input.attached,
            base: input.base,
            section: given(input.section),
            shift: given(input.shift),
            from: input.from,
            finger,
        },
        input.incoming.into(),
        input.outgoing.into(),
    );
    PlanOutput {
        turn: with(stack, |stack| stack.begin(screen)),
        incoming_from: plan.incoming_from,
        incoming_to: plan.incoming_to,
        outgoing_from: plan.outgoing_from,
        outgoing_to: plan.outgoing_to,
        duration: plan.duration,
        fade_duration: plan.fade_duration,
        incoming_backdrop: plan.incoming_backdrop.unwrap_or(-1.),
        outgoing_backdrop: plan.outgoing_backdrop.unwrap_or(-1.),
        alpha: plan.alpha,
        fades_incoming: plan.fades_incoming,
        parks_first: plan.parks_first,
    }
}

#[repr(C)]
#[derive(Default)]
struct SwipeOutput {
    active: f64,
    previous: f64,
    travelled: f64,
    active_rest: f64,
    previous_rest: f64,
    opacity: f32,
    covers: bool,
}

fn swipe(
    stage: StageInput,
    active: PageInput,
    previous: PageInput,
    shift: f64,
    delta: f64,
) -> SwipeOutput {
    let plan = SwipeBackPlan::new(stage.into(), active.into(), previous.into(), given(shift));
    let frame = plan.frame(delta);
    SwipeOutput {
        active: frame.active_x,
        previous: frame.previous_x,
        travelled: frame.travelled,
        active_rest: plan.active_rest_x,
        previous_rest: plan.previous_rest_x(),
        opacity: frame.active_opacity,
        covers: plan.covers_previous,
    }
}

control_calls! {
    fn loom_stack_new(root:u64) -> u64 = 0, open(root);
    fn loom_stack_free(stack:u64) -> () = (), drop(stacks().open.remove(&stack));
    fn loom_stack_command(stack:u64,input:CommandInput) -> OutcomeOutput = OutcomeOutput::default(), command(stack,input);
    fn loom_stack_read(stack:u64,out:*mut u64,capacity:usize) -> usize = 0, lend_mut(out,capacity,|out|read(stack,out));
    fn loom_stack_plan(stack:u64,screen:u64,input:ChangeInput) -> PlanOutput = PlanOutput::default(), plan(stack,screen,input);
    fn loom_stack_swipe(stage:StageInput,active:PageInput,previous:PageInput,shift:f64,delta:f64) -> SwipeOutput = SwipeOutput::default(), swipe(stage,active,previous,shift,delta);
}
