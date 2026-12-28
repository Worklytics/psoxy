// Assisted-by: Claude claude-opus-5-5
import test from 'ava';
import { callDataSourceEndpoints, endpointParams, mergePagesForRefs, unresolvedPlaceholder } from '../data-sources/runner.js';
import spec from '../data-sources/spec.js';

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

test('mergePagesForRefs: each page contributes its items once', (t) => {
  const pages = [{ data: { value: ['first'], '@odata.nextLink': 'next' } }, { data: { value: ['second'] } }];
  t.deepEqual(mergePagesForRefs(pages).value, ['first', 'second']);
});

test('spec: legacy azure-ad name maps to the Entra ID spec', (t) => {
  t.is(spec['azure-ad'], spec['msft-entra-id']);
});

// fake data source + recorded proxy calls, to exercise the runner's paging/refs loop without a deploy
function fakeRun(dataSource, responses, options = {}, statuses = () => 200) {
  const urls = [];
  const call = async ({ url }) => {
    urls.push(url);
    return { status: statuses(urls.length), data: responses(url, urls.length) };
  };
  const specs = { fake: dataSource };
  return callDataSourceEndpoints({ url: 'https://proxy.example', dataSource: 'fake', ...options }, { call, specs })
    .then((results) => ({ results, urls }));
}

const pagedSource = () => ({
  name: 'Fake',
  pageSizeParam: '$top',
  nextLinkAccessor: '@odata.nextLink',
  endpoints: [{ name: 'Users', path: '/v1.0/users', pagination: true }],
});

test('callDataSourceEndpoints: follows nextLink through the proxy, up to maxPages', async (t) => {
  const { results, urls } = await fakeRun(pagedSource(),
    (url, n) => ({ value: [`u${n}`], '@odata.nextLink': `https://graph.microsoft.com/v1.0/users?$skiptoken=t${n}` }),
    { paginate: true, pageSize: 2, maxPages: 2 });

  t.deepEqual(urls, [
    'https://proxy.example/v1.0/users?%24top=2',
    // nextLink host swapped for the proxy's, path and query kept
    'https://proxy.example/v1.0/users?$skiptoken=t1',
  ]);
  t.is(results.Users.pages.length, 2);
});

test('callDataSourceEndpoints: single call without page size when pagination is off', async (t) => {
  const { results, urls } = await fakeRun(pagedSource(),
    () => ({ value: ['u1'], '@odata.nextLink': 'https://graph.microsoft.com/v1.0/users?$skiptoken=t1' }));

  t.deepEqual(urls, ['https://proxy.example/v1.0/users']);
  t.is(results.Users.pages, undefined);
});

test('callDataSourceEndpoints: chains refs from a later page when the first page is empty', async (t) => {
  const source = pagedSource();
  source.endpoints = [
    { name: 'Users', path: '/v1.0/users', pagination: true, refs: [{ name: 'User', accessor: 'value[0].id', pathReplacement: '[user_id]' }] },
    { name: 'User', path: '/v1.0/users/[user_id]' },
  ];
  const { results, urls } = await fakeRun(source, (url) => {
    if (url.includes('$skiptoken')) {
      return { value: [{ id: 'abc' }] };
    }
    return url.includes('/users/') ? { id: 'abc' } : { value: [], '@odata.nextLink': 'https://graph.microsoft.com/v1.0/users?$skiptoken=t1' };
  }, { paginate: true });

  t.is(urls[2], 'https://proxy.example/v1.0/users/abc');
  t.falsy(results.User.skipped);
});

test('callDataSourceEndpoints: a failed continuation page fails the endpoint result', async (t) => {
  const { results } = await fakeRun(pagedSource(),
    (url, n) => (n === 1 ? { value: ['u1'], '@odata.nextLink': 'https://graph.microsoft.com/v1.0/users?$skiptoken=t1' } : {}),
    { paginate: true, maxPages: 3 },
    (n) => (n === 1 ? 200 : 403));

  t.is(results.Users.status, 403);
  t.deepEqual(results.Users.pages.map((page) => page.status), [200, 403]);
});
