/*
 * BME 450/550 Computational Neuroscience, Spring 2027: the one file to edit.
 *
 * Every date, module and assignment on the site comes from this object. The
 * schedule is built from it: each Tuesday and Thursday from firstClass to
 * lastClass becomes a class, an assignment's `launch` date puts "Launch" on
 * that day and its `due` date puts "Report" on that day, `sessions` adds or
 * renames special classes, and `breaks` removes classes. So to move an
 * assignment, change its launch or due date here and every page follows.
 *
 * Each assignment also has a background page, background/a1.html and so on,
 * which explains the model. Its `readings` are listed here, so the background
 * page and the course reading list both draw them from this file. A reading is
 * { authors, year, title, source, url, free, note }: `source` is the journal
 * with volume and pages, or the book and publisher; `url` is a DOI link where
 * there is one; `free` marks one anyone can read without a subscription.
 *
 * Dates are written 'YYYY-MM-DD'. If a date lands on a day with no class, or
 * inside a break, the site shows a yellow warning bar naming it.
 *
 * The site is public: no student names, no rosters, no grades, no email
 * addresses other than the instructor's.
 */
window.COURSE = {
    term: 'Spring 2027',
    status: 'Draft, Spring 2027',

    // Class meetings. Days are 0 = Sunday ... 6 = Saturday.
    meetingDays: [2, 4],
    meetingTime: '3:30 to 4:45 pm',
    room: 'Gorrie Hall 2215',
    // When the IDNE 702 TAs meet to plan each week.
    taMeeting: 'Wednesday, 2:00 to 4:30 pm',
    firstClass: '2027-01-12',
    lastClass: '2027-04-22',

    // No class on any day inside a break.
    breaks: [
        { start: '2027-03-15', end: '2027-03-21', title: 'Spring break', note: 'No class Tuesday Mar 16 or Thursday Mar 18.' },
    ],

    // UAB calendar dates shown on the schedule page.
    keyDates: [
        { date: '2027-01-11', title: 'Classes begin' },
        { date: '2027-01-18', title: 'Martin Luther King Jr. holiday' },
        { date: '2027-01-20', title: 'Last day to add a course' },
        { date: '2027-03-15', end: '2027-03-21', title: 'Spring break' },
        { date: '2027-03-26', title: 'Last day to withdraw with a W' },
        { date: '2027-04-23', title: 'Last day of class' },
        { date: '2027-04-26', end: '2027-04-30', title: 'Final exams' },
    ],

    // Special classes. `title` replaces the class's heading, `note` is added
    // under it, and `noReport: true` says no one reports that day.
    sessions: [
        { date: '2027-01-12', title: 'Kickoff', noReport: true,
          note: 'Charter, choose the overarching question, Cheaha accounts, the class repository, first mentor pairings. No report.' },
        { date: '2027-01-19', title: 'TA-led build session', noReport: true,
          note: 'Cheaha setup, repository practice, debugging. Run by the IDNE 702 TAs. Mark is away.' },
        { date: '2027-01-21', note: 'First report-outs, then a shorter launch.' },
        { date: '2027-01-26', note: 'Normal rhythm from here: launch on Thursday, report on Tuesday.' },
        { date: '2027-04-22', title: 'Last class', note: 'Integration and demo rehearsal.' },
    ],

    // Demo day sits in the final exam week, outside the regular classes.
    demoDay: { start: '2027-04-26', end: '2027-04-30', title: 'Demo day',
               note: 'In the final exam slot, date to be confirmed.' },

    // The overarching question, chosen or rewritten by the class in week 1.
    questions: [
        'How does a noisy, unreliable brain produce reliable behavior?',
        'Why spikes? Why all-or-none pulses rather than continuous signals?',
        'Does the wiring diagram determine the computation?',
        'Is the brain a prediction machine?',
    ],
    // Which question (1-based) the draft assignments assume, until the class chooses.
    assumedQuestion: 1,
    thread: 'When is a model of the brain an explanation, and when is it only a prediction?',

    // The five modules, in order, each a layer of the one class system.
    // Every assignment uses the template: question, start (the starting
    // point), minimum (the deliverable that counts as success), stretch, show
    // (what to show on Tuesday). `light: true` marks a lighter assignment and
    // `scheduleNote` adds a line to the schedule on its launch day.
    modules: [
        {
            number: 1,
            title: 'Biophysics of axon and synapse',
            layer: 'The parts',
            summary: 'How a membrane and its channels turn current into spikes, how a synapse turns spikes back into current, and how much of the noise in a neuron is in the parts themselves.',
            assignments: [
                {
                    id: 'A1', launch: '2027-01-14', due: '2027-01-21',
                    scheduleNote: 'First cycle adjusted: due Thursday, not Tuesday.',
                    title: 'An integrate-and-fire neuron and spike-timing reliability',
                    question: 'Does a neuron fire at the same moments every time it gets the same input? Compare constant input with a frozen, fluctuating input, after Mainen and Sejnowski (1995).',
                    start: 'Starter code in Python or MATLAB that makes the two inputs (a constant current and a frozen noisy current) and plots a spike raster, plus the live demo on the home page of this site. The neuron itself is yours to write.',
                    minimum: 'Your own integrate-and-fire neuron, written from scratch, with a raster of 20 repeated trials under constant input and under the same frozen noise on every trial, plus one number for how reliable the timing is.',
                    stretch: 'Map reliability against the noise amplitude and the membrane time constant, or show which features of the input the spikes lock to.',
                    show: 'The two rasters side by side, and your reliability number for each.',
                    readings: [
                        { authors: 'Mainen ZF, Sejnowski TJ', year: 1995, title: 'Reliability of spike timing in neocortical neurons',
                          source: 'Science 268:1503-1506', url: 'https://doi.org/10.1126/science.7770778',
                          note: 'The experiment A1 repeats in a model. Four pages; read it before you build.' },
                        { authors: 'Gerstner W, Kistler WM, Naud R, Paninski L', year: 2014, title: 'Neuronal Dynamics, section 1.3: Integrate-and-fire models',
                          source: 'Cambridge University Press', url: 'https://neuronaldynamics.epfl.ch/online/Ch1.S3.html', free: true,
                          note: 'The leaky integrate-and-fire model derived step by step, in a textbook that is free to read online.' },
                        { authors: 'Schreiber S, Fellous JM, Whitmer D, Tiesinga P, Sejnowski TJ', year: 2003, title: 'A new correlation-based measure of spike timing reliability',
                          source: 'Neurocomputing 52-54:925-931', url: 'https://doi.org/10.1016/S0925-2312(02)00838-X',
                          note: 'Where the reliability number on this page comes from.' },
                        { authors: 'Abbott LF', year: 1999, title: 'Lapicque\u2019s introduction of the integrate-and-fire model neuron (1907)',
                          source: 'Brain Research Bulletin 50:303-304', url: 'https://doi.org/10.1016/S0361-9230(99)00161-6',
                          note: 'Two pages of history: how old the model is, and what Lapicque actually proposed.' },
                    ],
                },
                {
                    id: 'A2', launch: '2027-01-21', due: '2027-01-26',
                    title: 'Hodgkin-Huxley with stochastic channels on Cheaha',
                    question: 'When ion channels open and close at random, how big does a patch of membrane need to be before its spikes become dependable?',
                    start: 'A Hodgkin-Huxley model with a stochastic channel option, set up as a Jupyter or MATLAB session on Cheaha through Open OnDemand.',
                    minimum: 'Voltage traces and spike-time jitter for a small and a large membrane patch under the same input.',
                    stretch: 'Sweep the number of channels and find where jitter stops mattering, or look for spontaneous spikes in the small patch.',
                    show: 'Small patch against large patch, the same input, and the jitter you measured.',
                },
                {
                    id: 'A3', launch: '2027-01-28', due: '2027-02-02',
                    title: 'A probabilistic synapse with short-term depression',
                    question: 'A single synapse often fails to release anything. How many synapses does it take to make transmission reliable?',
                    start: 'A model synapse with a release probability and a vesicle pool that runs down with use and recovers.',
                    minimum: 'The response of one synapse to a spike train, then the number of synapses needed to pass a signal reliably.',
                    stretch: 'Show what depression does to a fast versus a slow input rate, and what that could be good for.',
                    show: 'The failure rate against the number of synapses, and what depression changes.',
                },
            ],
        },
        {
            number: 2,
            title: 'Sensory coding (vision and audition)',
            layer: 'The inputs',
            summary: 'How eyes and ears turn the world into spikes, what a good code would look like, and how much of the world a noisy population of neurons can tell you.',
            assignments: [
                {
                    id: 'A4', launch: '2027-02-04', due: '2027-02-09',
                    title: 'A retina-style linear-nonlinear model on natural images',
                    question: 'Why does the retina throw so much of the image away, and could that be the efficient thing to do?',
                    start: 'A set of natural images, open or taken on a phone, and starter code for a center-surround filter followed by a nonlinearity.',
                    minimum: 'A linear-nonlinear model applied to natural images, showing how whitening flattens the image statistics.',
                    stretch: 'Add noise and find the filter that is best for each noise level, as efficient coding predicts.',
                    show: 'An image before and after the model, and the image statistics before and after.',
                },
                {
                    id: 'A5', launch: '2027-02-11', due: '2027-02-16',
                    title: 'A cochlear filter bank, phase locking and a Jeffress circuit',
                    question: 'How does the auditory system time sounds finely enough to tell where they come from?',
                    start: 'Recordings of your own voice from a phone or laptop microphone, and starter code for a bank of band-pass filters.',
                    minimum: 'A filter bank run on your own voice, spikes that phase lock to it, and a Jeffress delay-line circuit that recovers the direction of a sound from the time difference between two ears.',
                    stretch: 'Make it work in noise or with two sound sources at once.',
                    show: 'Your voice as the filter bank sees it, and your circuit pointing to the source.',
                },
                {
                    id: 'A6', launch: '2027-02-18', due: '2027-02-23',
                    title: 'Decoding a stimulus from a noisy population',
                    question: 'Single neurons are noisy. How many does it take to read out a stimulus reliably?',
                    start: 'A population of model neurons with tuning curves and noisy spike counts, and a simple decoder to build on.',
                    minimum: 'A decoder that estimates the stimulus from one trial of population activity, and its error against the number of neurons.',
                    stretch: 'Compare two decoders, or make the noise correlated between neurons and see what changes.',
                    show: 'Decoding error against population size, and where it stops getting better.',
                },
            ],
        },
        {
            number: 3,
            title: 'Planning and decision-making',
            layer: 'The core',
            summary: 'How noisy evidence becomes a choice, how two senses are combined, and how a brain learns what to expect.',
            assignments: [
                {
                    id: 'A7', launch: '2027-02-25', due: '2027-03-02',
                    title: 'Your own reaction times and a drift-diffusion model',
                    question: 'Can one simple model explain both how fast and how accurately you decide?',
                    start: 'A short browser reaction-time task to run on yourself, and starter code for a drift-diffusion model.',
                    minimum: 'Your own reaction times and accuracy at two or more levels of difficulty, fitted with a drift-diffusion model.',
                    stretch: 'Change the instructions (speed against accuracy) and see which parameter of the model moves.',
                    show: 'Your reaction-time distributions with the model laid over them.',
                },
                {
                    id: 'A8', launch: '2027-03-04', due: '2027-03-09',
                    title: 'Bayesian combination of vision and hearing',
                    question: 'When your eyes and ears disagree about where something is, do you weigh them the way a Bayesian observer would?',
                    start: 'A browser task that flashes a light and plays a sound at nearby places, and starter code for a Bayesian observer.',
                    minimum: 'Your own localization with vision alone, hearing alone, and both, compared with the Bayesian prediction for the combined case.',
                    stretch: 'Blur the visual target and test whether your weighting shifts toward hearing as the model predicts.',
                    show: 'Prediction against your own data for the combined condition.',
                },
                {
                    id: 'A9', launch: '2027-03-11', due: '2027-03-23', light: true,
                    scheduleNote: 'Light assignment, due after spring break.',
                    title: 'A temporal-difference learning agent and the dopamine prediction error',
                    question: 'How can a learner predict reward from noisy experience, and what would its error signal look like in the brain?',
                    start: 'A small temporal-difference learning agent in a simple task with a cue and a delayed reward.',
                    minimum: 'The prediction error at the cue and at the reward, before and after learning.',
                    stretch: 'Make the reward unreliable, or leave it out on some trials, and compare the error signal with what dopamine neurons are known to do.',
                    show: 'The prediction error moving from the reward to the cue as the agent learns.',
                },
            ],
        },
        {
            number: 4,
            title: 'Synthesis of motor responses',
            layer: 'The output',
            summary: 'How a noisy brain still moves a body accurately: noise in movement, decoding intended movement, and closing the loop from a decision to an action.',
            assignments: [
                {
                    id: 'A10', launch: '2027-03-25', due: '2027-03-30',
                    title: 'Your own movement noise with a phone accelerometer',
                    question: 'Does the noise in a movement grow with the force behind it? Test the idea of Harris and Wolpert (1998) on yourself.',
                    start: 'A phone accelerometer app or a small browser page that logs acceleration, and code to read the recordings.',
                    minimum: 'Recordings of your own hand held still, or moving, at several levels of effort, and the variability against force.',
                    stretch: 'Show what signal-dependent noise implies about the best way to move to a target.',
                    show: 'Your noise against force plot, and whether it is a straight line.',
                },
                {
                    id: 'A11', launch: '2027-04-01', due: '2027-04-06',
                    title: 'A Kalman-filter reach decoder',
                    question: 'How well can intended movement be read out of a noisy population of motor cortex neurons?',
                    start: 'Simulated motor cortex activity during reaches, or an open reaching dataset from DANDI, and starter code for a linear decoder.',
                    minimum: 'A Kalman filter that decodes hand position or velocity from population activity, compared with a simpler decoder.',
                    stretch: 'Train on one day and test on another, or test with fewer neurons.',
                    show: 'Decoded against true reach paths.',
                },
                {
                    id: 'A12', launch: '2027-04-08', due: '2027-04-13',
                    title: 'Closing the loop from a decision to a simulated body',
                    question: 'Can a decision model drive a simulated body to act reliably, even with noise at every stage?',
                    start: 'The class’s decision model from Module 3 and a simple simulated arm or body.',
                    minimum: 'A loop in which a decision launches a movement and the outcome is fed back.',
                    stretch: 'Add sensory feedback during the movement so it can correct itself.',
                    show: 'The loop running live, and one case where it fails.',
                },
            ],
        },
        {
            number: 5,
            title: 'Systems',
            layer: 'The whole system',
            summary: 'Connect the four layers into one class system, and prepare for demo day.',
            assignments: [
                {
                    id: 'A13', launch: '2027-04-15', due: '2027-04-20',
                    title: 'Connect the class system and prepare for demo day',
                    question: 'Put together, do the parts, inputs, core and output make a system that behaves reliably?',
                    start: 'Everyone’s code and explainers in the class repository.',
                    minimum: 'Your layer connected to its neighbors, with one run of the whole system end to end.',
                    stretch: 'Find where noise is amplified or cancelled as it passes through the system.',
                    show: 'The whole system running, and your part in it.',
                },
            ],
        },
    ],

    // Grading weights, in percent. They should add up to 100.
    grading: [
        { component: 'Weekly builds', detail: 'Code, README and tests in the class repository', weight: 40 },
        { component: 'Tuesday report-outs', detail: 'The live demo, the figure and the explanation', weight: 20 },
        { component: 'Learning log', detail: 'A short weekly entry plus a final reflection that shows understanding of every layer, not only the student’s own', weight: 20 },
        { component: 'Demo day and the final class system', detail: 'BME 550 students’ Specific Aims page is graded here', weight: 20 },
    ],
};
