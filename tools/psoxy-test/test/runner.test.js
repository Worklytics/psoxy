// Assisted-by: Claude claude-opus-5-5
import test from 'ava';
import { endpointParams, unresolvedPlaceholder } from '../data-sources/runner.js';

test('endpointParams: adds page-size param only when paginating', (t) => {
  const endpoint = { params: { $select: 'id' }, pagination: true };
  t.deepEqual(endpointParams(endpoint, '$top', false, 5), { $select: 'id' });
  t.deepEqual(endpointParams(endpoint, '$top', true, 5), { $select: 'id', $top: 5 });
});

test('endpointParams: endpoint can opt out of the page-size param', (t) => {
  // eg, rules don't allow $top there; next links are still followed by the runner
  const endpoint = { pagination: true, pageSizeParam: null };
  t.deepEqual(endpointParams(endpoint, '$top', true, 5), {});
});

test('endpointParams: does not mutate the spec endpoint', (t) => {
  const endpoint = { params: { $select: 'id' }, pagination: true };
  endpointParams(endpoint, '$top', true, 5);
  t.deepEqual(endpoint.params, { $select: 'id' });
});

test('unresolvedPlaceholder: reports placeholders not filled by previous responses', (t) => {
  t.is(unresolvedPlaceholder('/v1.0/users/abc/onlineMeetings/[meeting_id]/attendanceReports'), '[meeting_id]');
  t.is(unresolvedPlaceholder('/v1.0/users/p~abc_-123/chats'), undefined);
  // OData function-call / key syntax isn't a placeholder
  t.is(unresolvedPlaceholder("/v1.0/users/abc/mailFolders('SentItems')/messages"), undefined);
  t.is(unresolvedPlaceholder('/v1.0/communications/callRecords/getPstnCalls(fromDateTime=2026-01-01,toDateTime=2026-01-31)'), undefined);
});
