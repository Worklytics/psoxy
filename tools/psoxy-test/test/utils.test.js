import test from 'ava';
import * as td from 'testdouble';
import {
  addFilenameSuffix,
  buildHttpsRequestOptions,
  executeWithRetry,
  request,
  resolveHTTPMethod,
  resolveAWSRegion,
  transformSpecWithResponse,
  parseBucketOption,
} from '../lib/utils.js';
import spec from '../data-sources/spec.js';
import { createRequire } from 'module';

const require = createRequire(import.meta.url);
// Unorthodox approach: load actual JSON response examples used by Psoxy backend
const slackResponse = require('../../../docs/sources/slack/slack-discovery-api/example-api-responses/original/discovery-enterprise-info.json');
const calendarEventsResponse = require('../../../docs/sources/google-workspace/calendar/example-api-responses/original/events.json');

test('Transform data sources spec with API responses: param replacement', (t) => {
  const unknownSpec = spec['foo'];
  let result = transformSpecWithResponse('', slackResponse, unknownSpec);
  t.deepEqual(result, {});

  const slackSpec = spec['slack-discovery-api'];

  result = transformSpecWithResponse('Workspaces', {}, slackSpec);
  t.deepEqual(result, slackSpec);

  result = transformSpecWithResponse('Workspaces', slackResponse,
    slackSpec);
  const workspaceConversationsEndpoint = result.endpoints.find(
    (endpoint) => endpoint.name === 'Workspace Conversations'
  );

  // `team` param replacement
  t.is(workspaceConversationsEndpoint.params.team, slackResponse.enterprise.teams[0].id);
});

test('Transform data sources spec with API responses: path replacement', (t) => {
  const gcalSpec = spec['gcal'];
  const result = transformSpecWithResponse('Events',
    calendarEventsResponse, gcalSpec);

  // [event_id] path replacement
  const eventEndpoint = result.endpoints.find((endpoint) => endpoint.name === 'Event');
  t.true(eventEndpoint.path.endsWith(calendarEventsResponse.items[0].id));
});

test('Transform data sources spec with API responses: templated param replacement', (t) => {
  // eg, MSFT Teams online meeting looked up by the join URL of a meeting chat
  const msftSpec = {
    endpoints: [
      {
        name: 'User Meeting Chats',
        refs: [
          { name: 'Online Meeting', accessor: 'value[0].onlineMeetingInfo.organizer.id', pathReplacement: '[organizer_id]' },
          { name: 'Online Meeting', accessor: 'value[0].onlineMeetingInfo.joinWebUrl', paramReplacement: '$filter', paramTemplate: "JoinWebUrl eq '{value}'" },
        ],
      },
      { name: 'Online Meeting', path: '/v1.0/users/[organizer_id]/onlineMeetings' },
    ],
  };
  const response = { value: [{ onlineMeetingInfo: { joinWebUrl: 'https://teams.microsoft.com/l/meetup-join/x', organizer: { id: 'p~abc' } } }] };

  const result = transformSpecWithResponse('User Meeting Chats', response, msftSpec);
  const onlineMeeting = result.endpoints.find((endpoint) => endpoint.name === 'Online Meeting');

  t.is(onlineMeeting.path, '/v1.0/users/p~abc/onlineMeetings');
  // target had no params: created, with the templated value
  t.deepEqual(onlineMeeting.params, { $filter: "JoinWebUrl eq 'https://teams.microsoft.com/l/meetup-join/x'" });
});

test('Resolve HTTP method', (t) => {
  // Endpoint without method specified, defaults to 'GET'
  t.is(resolveHTTPMethod('/gmail/v1/users/me/messages'), 'GET');
  // Unknown endpoint (not in spec), defaults to 'GET'
  t.is(resolveHTTPMethod('/foo/bar'), 'GET');
  t.is(resolveHTTPMethod('/2/team/members/list_v2'), 'POST');
  // if body is specified, defaults to 'POST'
  t.is(resolveHTTPMethod('/foo/bar', { body: 'baz' }), 'POST');
});

test('Execute with retry: make "n" attempts if conditions met', async (t) => {
  const work = td.func('work');
  const onErrorStop = td.func('onErrorStop');
  const logger = td.object({ info: () => {} });
  const attempts = 2;
  const delay = 1; // timeout, make test to not wait

  td.when(work()).thenThrow(new Error());
  td.when(onErrorStop(td.matchers.isA(Error))).thenReturn(false);

  t.falsy(await executeWithRetry(work, onErrorStop, logger, attempts, delay),
    'Undefined result after retries');

  td.verify(work, { times: attempts });
});

test('Execute with retry: does not retry if worker returns value', async (t) => {
  const work = td.func('work');
  td.when(work()).thenReturn(true);

  t.is(await executeWithRetry(work), true);
});

test('Execute with retry: stops on error callback', async (t) => {
  const work = td.func('work');
  const onErrorStop = td.func('onErrorStop');

  td.when(work()).thenThrow(new Error());
  td.when(onErrorStop(td.matchers.isA(Error))).thenReturn(true);

  await t.throwsAsync(async () => {
		await executeWithRetry(work, onErrorStop);
	}, {instanceOf: Error});
});

test('Parse bucket input option', (t) => {

  const result = parseBucketOption('foo');
  t.is(result.bucket, 'foo');
  t.is(result.path, '');

  const result2 = parseBucketOption('foo/bar');
  t.is(result2.bucket, 'foo');
  t.is(result2.path, 'bar');

  const result3 = parseBucketOption('foo/bar/baz/');
  t.is(result3.bucket, 'foo');
  t.is(result3.path, 'bar/baz/');
});

test('Resolve AWS region', (t) => {
  t.is('ap-southeast-4', resolveAWSRegion(new URL('https://49eo5h5k99.execute-api.ap-southeast-4.amazonaws.com')));
  t.is('us-east-1', resolveAWSRegion(new URL('https://foo.com')));
  t.is('us-east-1', resolveAWSRegion(''));
})

test('buildHttpsRequestOptions: IP host and allowInsecureTls', (t) => {
  const opts = buildHttpsRequestOptions(
    'https://203.0.113.10/myenv-outlook-cal/calendar/v3/calendars/primary?page=1',
    'GET',
    { Authorization: 'Bearer x' },
    { allowInsecureTls: true }
  );
  t.is(opts.hostname, '203.0.113.10');
  t.is(opts.port, 443);
  t.is(opts.path, '/myenv-outlook-cal/calendar/v3/calendars/primary?page=1');
  t.false(opts.rejectUnauthorized);
});

test('buildHttpsRequestOptions: custom domain without allowInsecureTls', (t) => {
  const opts = buildHttpsRequestOptions(
    'https://proxy.example.com/myenv-outlook-cal/',
    'GET',
    {}
  );
  t.is(opts.hostname, 'proxy.example.com');
  t.is(opts.rejectUnauthorized, undefined);
});

test('buildHttpsRequestOptions: rejects non-https URLs', (t) => {
  t.throws(
    () => buildHttpsRequestOptions('http://203.0.113.10/path', 'GET', {}),
    { message: /require https/i }
  );
});

test('request: invalid cacert path rejects the Promise', async (t) => {
  try {
    await request('https://203.0.113.10/', 'GET', {}, {}, {
      cacert: '/nonexistent/path/to/cacert.pem',
    });
    t.fail('expected request to reject');
  } catch (err) {
    t.is(err.status, 'ENOENT');
    t.regex(err.statusMessage, /no such file/i);
  }
});

test('Add filename suffix', (t) => {
  t.is(addFilenameSuffix('foo.csv', 'bar'), 'foo-bar.csv');
  t.is(addFilenameSuffix('folder-test-example-001.csv', 1701711533220),
    'folder-test-example-001-1701711533220.csv');
  t.is(addFilenameSuffix('folder/test/example-001.csv', 1701711533220),
    'example-001-1701711533220.csv');
  t.is(addFilenameSuffix('', 1701711533220), '');
  t.is(addFilenameSuffix(null, 'foo'), '');
  // Compound extensions: suffix goes before the full compound extension
  t.is(addFilenameSuffix('events0.ndjson.gz', 1775019339023),
    'events0-1775019339023.ndjson.gz');
  t.is(addFilenameSuffix('events0.jsonl.gz', 1775019339023),
    'events0-1775019339023.jsonl.gz');
  t.is(addFilenameSuffix('data.csv.gz', 'bar'), 'data-bar.csv.gz');
  t.is(addFilenameSuffix('folder/test/data.ndjson.gz', 1701711533220),
    'data-1701711533220.ndjson.gz');
})
