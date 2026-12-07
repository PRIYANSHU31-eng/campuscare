import {SEED_CORPUS} from './algorithms';
import {REALISTIC_TRAIN} from './complaint-corpus';
import type {Complaint} from './models';

export function complaintClassifierTraining(tickets: readonly Pick<Complaint, 'title' | 'item' | 'category' | 'verification'>[]) {
 const campus = tickets.filter(ticket => ticket.verification === 'verified').map(ticket => ({
  text: `${ticket.title} ${ticket.item}`,
  label: ticket.category,
 }));
 return {campus, training: [...SEED_CORPUS, ...REALISTIC_TRAIN, ...campus]};
}
