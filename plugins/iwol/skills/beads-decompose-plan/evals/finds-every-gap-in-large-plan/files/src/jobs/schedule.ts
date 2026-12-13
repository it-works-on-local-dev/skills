export interface Job {
  name: string;
  // Local time of day, as HH:MM.
  at: string;
  run: () => Promise<void>;
}

// The worker process runs each job once a day at its time. No jobs yet.
export const jobs: Job[] = [];
