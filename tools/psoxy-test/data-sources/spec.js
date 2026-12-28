/**
 * ISO-8601 instant (or, with dateOnly, YYYY-MM-DD) n days before now -- for date windows in
 * Microsoft Graph calls (eg, calendarView, getPstnCalls)
 */
const msftDaysAgo = (days, dateOnly = false) => {
  const iso = new Date(Date.now() - days * 24 * 60 * 60 * 1000).toISOString();
  return dateOnly ? iso.slice(0, 10) : iso.replace(/\.\d{3}Z$/, 'Z');
};

const spec = {
  asana: {
    name: 'Asana',
    endpoints: [
      {
        name: 'Workspaces',
        path: '/api/1.0/workspaces',
        refs: [
          {
            name: 'Workspace Users',
            accessor: 'data[0].gid',
            paramReplacement: 'workspace',
          },
          {
            name: 'Workspace Teams',
            accessor: 'data[0].gid',
            pathReplacement: '[workspace_id]',
          },
        ],
      },
      {
        name: 'Workspace Users',
        path: '/api/1.0/users',
        params: { workspace: null, limit: 10 },
      },
      {
        name: 'Workspace Teams',
        path: '/api/1.0/workspaces/[workspace_id]/teams',
        param: { limit: 10 },
        refs: [
          {
            name: 'Team Projects',
            accessor: 'data[0].gid',
            pathReplacement: '[team_id]',
          },
        ],
      },
      {
        name: 'Team Projects',
        path: '/api/1.0/teams/[team_id]/projects',
        param: { limit: 10 },
        refs: [
          {
            name: 'Tasks',
            accessor: 'data[0].gid',
            paramReplacement: 'project',
          },
        ],
      },
      {
        name: 'Tasks',
        path: '/api/1.0/tasks',
        params: { limit: 10, project: null },
        refs: [
          {
            name: 'Task',
            accessor: 'data[0].gid',
            pathReplacement: '[task_id]',
          },
          {
            name: 'Task Stories',
            accessor: 'data[0].gid',
            pathReplacement: '[task_id]',
          },
        ]
      },
      {
        name: 'Task',
        path: '/api/1.0/tasks/[task_id]',
      },
      {
        name: 'Task Stories',
        path: '/api/1.0/tasks/[task_id]/stories',
      }
    ],
  },
  'dropbox-business': {
    name: 'Dropbox Business',
    endpoints: [
      {
        name: 'Team Members',
        path: '/2/team/members/list_v2',
        method: 'POST',
      },
      {
        name: 'Groups on a Team',
        path: '/2/team/groups/list',
        method: 'POST',
      },
      {
        name: 'Team events',
        path: '/2/team_log/get_events',
        method: 'POST',
      }
    ],
  },
  gcal: {
    name: 'Google Calendar',
    endpoints: [
      {
        name: 'Primary',
        path: '/calendar/v3/calendars/primary',
      },
      {
        name: 'Settings',
        path: '/calendar/v3/users/me/settings',
      },
      {
        name: 'Events',
        path: '/calendar/v3/calendars/primary/events',
        params: { maxResults: 10 },
        refs: [
          {
            name: 'Event',
            accessor: 'items[0].id',
            pathReplacement: '[event_id]',
          },
        ],
      },
      {
        name: 'Event',
        path: '/calendar/v3/calendars/primary/events/[event_id]',
      },
    ],
  },
  gdirectory: {
    name: 'Google Directory',
    endpoints: [
      {
        name: 'Domains',
        path: '/admin/directory/v1/customer/my_customer/domains',
      },
      {
        name: 'Groups',
        path: '/admin/directory/v1/groups',
        params: { customer: 'my_customer', maxResults: 10 },
        refs: [
          {
            name: 'Group',
            accessor: 'groups[0].id',
            pathReplacement: '[group_id]',
          },
          {
            name: 'Group Members',
            accessor: 'groups[0].id',
            pathReplacement: '[group_id]',
          },
        ],
      },
      {
        name: 'Group',
        path: '/admin/directory/v1/groups/[group_id]',
      },
      {
        name: 'Group Members',
        path: '/admin/directory/v1/groups/[group_id]/members',
      },
      {
        name: 'Users',
        path: '/admin/directory/v1/users',
        params: { customer: 'my_customer' },
        refs: [
          {
            name: 'User Details',
            accessor: 'users[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'User Thumbnail',
            accessor: 'users[0].id',
            pathReplacement: '[user_id]',
          },
        ],
      },
      {
        name: 'User Details',
        path: '/admin/directory/v1/users/[user_id]',
      },
      {
        name: 'User Thumbnail',
        path: '/admin/directory/v1/users/[user_id]/photos/thumbnail',
      },
      {
        name: 'Roles',
        path: '/admin/directory/v1/customer/my_customer/roles',
        params: { maxResults: 10 },
      },
      {
        name: 'Role Assingments',
        path: '/admin/directory/v1/customer/my_customer/roleassignments',
        params: { maxResults: 10 },
      },
    ],
  },
  gdrive: {
    name: 'Google Drive',
    endpoints: [
      {
        name: 'Files v2 API',
        path: '/drive/v2/files',
        refs: [
          {
            name: 'File Details v2 API',
            accessor: 'files[0].id',
            pathReplacement: '[file_id]',
          },
          {
            name: 'File Revisions',
            accessor: 'files[0].id',
            pathReplacement: '[file_id]',
          },
          {
            name: 'File Permissions',
            accessor: 'files[0].id',
            pathReplacement: '[file_id]',
          },
          {
            name: 'File Comments',
            accessor: 'files[0].id',
            pathReplacement: '[file_id]',
          },
          {
            name: 'File Comment Details',
            accessor: 'files[0].id',
            pathReplacement: '[file_id]',
          },
          {
            name: 'File Comment Replies',
            accessor: 'files[0].id',
            pathReplacement: '[file_id]',
          },
        ],
      },
      {
        name: 'Files v3 API',
        path: '/drive/v3/files',
        refs: [
          {
            name: 'File Details v3 API',
            accessor: 'files[0].id',
            pathReplacement: '[file_id]',
          },
        ],
      },
      {
        name: 'File Details v2 API',
        path: '/drive/v2/files/[file_id]',
        params: { fields: '*' },
      },
      {
        name: 'File Details v3 API',
        path: '/drive/v3/files/[file_id]',
        params: { fields: '*' },
      },
      {
        name: 'File Revisions',
        path: '/drive/v2/files/[file_id]/revisions',
      },
      {
        name: 'File Permissions',
        path: '/drive/v2/files/[file_id]/permissions',
      },
      {
        name: 'File Comments',
        path: '/drive/v2/files/[file_id]/comments',
        refs: [
          {
            name: 'File Comment Details',
            accessor: 'items[0].id',
            pathReplacement: '[comment_id]',
          },
          {
            name: 'File Comment Replies',
            accessor: 'items[0].id',
            pathReplacement: '[comment_id]',
          },
        ],
      },
      {
        name: 'File Comment Details',
        path: '/drive/v2/files/[file_id]/comments/[comment_id]',
      },
      {
        name: 'File Comment Replies',
        path: '/drive/v2/files/[file_id]/comments/[comment_id]/replies',
      },
    ],
  },
  gmail: {
    name: 'GMail',
    endpoints: [
      {
        name: 'Messages',
        path: '/gmail/v1/users/me/messages',
        params: { maxResults: 10 },
        refs: [
          {
            name: 'Message Details',
            accessor: 'messages[0].id',
            pathReplacement: '[message_id]',
          },
        ],
      },
      {
        name: 'Message Details',
        path: '/gmail/v1/users/me/messages/[message_id]',
        params: { format: 'metadata' },
      },
    ],
  },
  'google-chat': {
    name: 'Google Chat',
    endpoints: [
      {
        name: 'Messages',
        path: '/admin/reports/v1/activity/users/all/applications/chat',
        params: { maxResults: 10 },
      },
    ],
  },
  'google-meet': {
    name: 'Google Meet',
    endpoints: [
      {
        name: 'Messages',
        path: '/admin/reports/v1/activity/users/all/applications/meet',
        params: { maxResults: 10 },
      },
    ],
  },
  'msft-copilot': {
    name: 'Microsoft Copilot',
    pageSizeParam: '$top',
    nextLinkAccessor: '@odata.nextLink',
    endpoints: [
      {
        name: 'Users',
        path: '/v1.0/users',
        params: { $select: 'id,mail,otherMails' },
        pagination: true,
        refs: [
          {
            name: 'User',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Interaction History',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
        ],
      },
      {
        name: 'User',
        path: '/v1.0/users/[user_id]',
        params: { $select: 'id,mail' },
      },
      {
        name: 'Interaction History',
        path: '/beta/copilot/users/[user_id]/interactionHistory/getAllEnterpriseInteractions',
        // same shape Worklytics sends (ODataGraphRequest.toFilter): Graph requires both bounds
        params: { $filter: `createdDateTime gt ${msftDaysAgo(30)} and createdDateTime lt ${msftDaysAgo(0)}` },
        pagination: true,
      },
    ],
  },
  'msft-entra-id': {
    name: 'Entra ID',
    pageSizeParam: '$top',
    nextLinkAccessor: '@odata.nextLink',
    endpoints: [
      {
        name: 'Users',
        path: '/v1.0/users',
        params: { $select: 'id,mail,otherMails,proxyAddresses,employeeId,accountEnabled' },
        pagination: true,
        refs: [
          {
            name: 'User',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
        ],
      },
      {
        name: 'User',
        path: '/v1.0/users/[user_id]',
        params: { $select: 'id,mail,otherMails,proxyAddresses,employeeId,accountEnabled' },
      },
      {
        name: 'Groups',
        path: '/v1.0/groups',
        pagination: true,
        refs: [
          {
            name: 'Group',
            accessor: 'value[0].id',
            pathReplacement: '[group_id]',
          },
          {
            name: 'Group Members',
            accessor: 'value[0].id',
            pathReplacement: '[group_id]',
          },
        ],
      },
      {
        name: 'Group',
        path: '/v1.0/groups/[group_id]',
      },
      {
        name: 'Group Members',
        path: '/v1.0/groups/[group_id]/members',
        params: { $select: 'id', $count: 'true' },
        pagination: true,
      },
    ],
  },
  'msft-onedrive': {
    name: 'Microsoft OneDrive',
    pageSizeParam: '$top',
    nextLinkAccessor: '@odata.nextLink',
    endpoints: [
      {
        name: 'Users',
        path: '/v1.0/users',
        params: { $select: 'id,mail,otherMails' },
        pagination: true,
        refs: [
          {
            name: 'User Drives',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
        ],
      },
      {
        name: 'Groups',
        path: '/v1.0/groups',
        pagination: true,
        refs: [
          {
            name: 'Group Drives',
            accessor: 'value[0].id',
            pathReplacement: '[group_id]',
          },
        ],
      },
      {
        name: 'User Drives',
        path: '/v1.0/users/[user_id]/drives',
        params: { $select: 'id,driveType,system,createdBy,createdDateTime,lastModifiedBy,lastModifiedDateTime' },
        pagination: true,
        refs: [
          {
            name: 'Drive Delta',
            accessor: 'value[0].id',
            pathReplacement: '[drive_id]',
          },
          {
            name: 'Drive Activities',
            accessor: 'value[0].id',
            pathReplacement: '[drive_id]',
          },
          {
            name: 'Item Activities',
            accessor: 'value[0].id',
            pathReplacement: '[drive_id]',
          },
        ],
      },
      {
        name: 'Group Drives',
        path: '/v1.0/groups/[group_id]/drives',
        pagination: true,
      },
      {
        name: 'Drive Delta',
        path: '/v1.0/drives/[drive_id]/root/delta',
        pagination: true,
        refs: [
          {
            name: 'Item Activities',
            accessor: 'value[0].id',
            pathReplacement: '[item_id]',
          },
        ],
      },
      {
        name: 'Drive Activities',
        path: '/v1.0/drives/[drive_id]/activities',
        pagination: true,
        // rules only allow $expand/$skiptoken here: follow next links, but don't send $top
        pageSizeParam: null,
      },
      {
        name: 'Item Activities',
        path: '/v1.0/drives/[drive_id]/items/[item_id]/activities',
        pagination: true,
        // rules only allow $expand/$skiptoken here: follow next links, but don't send $top
        pageSizeParam: null,
      },
    ],
  },
  'msft-teams': {
    name: 'Microsoft Teams',
    pageSizeParam: '$top',
    nextLinkAccessor: '@odata.nextLink',
    endpoints: [
      {
        name: 'Users',
        path: '/v1.0/users',
        params: { $select: 'id,mail,otherMails' },
        pagination: true,
        refs: [
          {
            name: 'User',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'User Chats',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'User Meeting Chats',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
        ],
      },
      {
        name: 'User',
        path: '/v1.0/users/[user_id]',
        params: { $select: 'id,mail' },
      },
      {
        name: 'User Chats',
        path: '/v1.0/users/[user_id]/chats',
        params: { $expand: 'lastMessagePreview' },
        pagination: true,
        refs: [
          {
            name: 'Chat Messages',
            accessor: 'value[0].id',
            pathReplacement: '[chat_id]',
          },
        ],
      },
      {
        // meeting chats carry the online meeting's join URL and organizer, used to look up the
        // meeting and its attendance reports below
        name: 'User Meeting Chats',
        path: '/v1.0/users/[user_id]/chats',
        params: { $expand: 'lastMessagePreview', $filter: "chatType eq 'meeting'" },
        pagination: true,
        refs: [
          {
            name: 'Online Meeting',
            accessor: 'value[0].onlineMeetingInfo.organizer.id',
            pathReplacement: '[organizer_id]',
          },
          {
            name: 'Online Meeting',
            accessor: 'value[0].onlineMeetingInfo.joinWebUrl',
            paramReplacement: '$filter',
            paramTemplate: "JoinWebUrl eq '{value}'",
          },
          {
            name: 'Meeting Attendance Reports',
            accessor: 'value[0].onlineMeetingInfo.organizer.id',
            pathReplacement: '[organizer_id]',
          },
          {
            name: 'Meeting Attendance Report',
            accessor: 'value[0].onlineMeetingInfo.organizer.id',
            pathReplacement: '[organizer_id]',
          },
        ],
      },
      {
        name: 'Chat Messages',
        path: '/v1.0/chats/[chat_id]/messages',
        pagination: true,
      },
      {
        name: 'Online Meeting',
        path: '/v1.0/users/[organizer_id]/onlineMeetings',
        params: {},
        refs: [
          {
            name: 'Meeting Attendance Reports',
            accessor: 'value[0].id',
            pathReplacement: '[meeting_id]',
          },
          {
            name: 'Meeting Attendance Report',
            accessor: 'value[0].id',
            pathReplacement: '[meeting_id]',
          },
        ],
      },
      {
        name: 'Meeting Attendance Reports',
        path: '/v1.0/users/[organizer_id]/onlineMeetings/[meeting_id]/attendanceReports',
        pagination: true,
        refs: [
          {
            name: 'Meeting Attendance Report',
            accessor: 'value[0].id',
            pathReplacement: '[report_id]',
          },
        ],
      },
      {
        name: 'Meeting Attendance Report',
        path: '/v1.0/users/[organizer_id]/onlineMeetings/[meeting_id]/attendanceReports/[report_id]',
        params: { $expand: 'attendanceRecords' },
      },
      {
        name: 'Teams',
        path: '/v1.0/teams',
        pagination: true,
        refs: [
          {
            name: 'Teams Channels',
            accessor: 'value[0].id',
            pathReplacement: '[team_id]',
          },
          {
            name: 'Channel Messages',
            accessor: 'value[0].id',
            pathReplacement: '[team_id]',
          },
          {
            name: 'Channel Messages Delta',
            accessor: 'value[0].id',
            pathReplacement: '[team_id]',
          },
        ],
      },
      {
        name: 'Teams Channels',
        path: '/v1.0/teams/[team_id]/allChannels',
        pagination: true,
        // rules only allow $select/$filter here: follow next links, but don't send $top
        pageSizeParam: null,
        refs: [
          {
            name: 'Channel Messages',
            accessor: 'value[0].id',
            pathReplacement: '[channel_id]',
          },
          {
            name: 'Channel Messages Delta',
            accessor: 'value[0].id',
            pathReplacement: '[channel_id]',
          },
        ],
      },
      {
        name: 'Channel Messages',
        path: '/v1.0/teams/[team_id]/channels/[channel_id]/messages',
        pagination: true,
      },
      {
        name: 'Channel Messages Delta',
        path: '/v1.0/teams/[team_id]/channels/[channel_id]/messages/delta',
        pagination: true,
      },
      {
        name: 'Call Records',
        path: '/v1.0/communications/callRecords',
        pagination: true,
        // rules don't allow $top here: follow next links only
        pageSizeParam: null,
        refs: [
          {
            name: 'Call Record',
            accessor: 'value[0].id',
            pathReplacement: '[call_record_id]',
          },
        ],
      },
      {
        name: 'Call Record',
        path: '/v1.0/communications/callRecords/[call_record_id]',
        params: { $expand: 'sessions($expand=segments)' },
      },
      {
        name: 'PSTN Calls',
        path: `/v1.0/communications/callRecords/getPstnCalls(fromDateTime=${msftDaysAgo(30, true)},toDateTime=${msftDaysAgo(0, true)})`,
        pagination: true,
        // rules don't allow $top here: follow next links only
        pageSizeParam: null,
      },
      {
        name: 'Direct Routing Calls',
        path: `/v1.0/communications/callRecords/getDirectRoutingCalls(fromDateTime=${msftDaysAgo(30, true)},toDateTime=${msftDaysAgo(0, true)})`,
        pagination: true,
        // rules don't allow $top here: follow next links only
        pageSizeParam: null,
      },
    ],
  },
  'outlook-cal': {
    name: 'Outlook Calendar',
    pageSizeParam: '$top',
    nextLinkAccessor: '@odata.nextLink',
    endpoints: [
      {
        name: 'Users',
        path: '/v1.0/users',
        params: { $select: 'id,mail,otherMails' },
        pagination: true,
        refs: [
          {
            name: 'User',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Calendar View',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Events',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Event',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Mailbox Settings',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
        ],
      },
      {
        name: 'User',
        path: '/v1.0/users/[user_id]',
        params: { $select: 'id,mail' },
      },
      {
        name: 'Calendar View',
        path: '/v1.0/users/[user_id]/calendar/calendarView',
        // wide enough window that a page size of a few events yields an @odata.nextLink to follow
        params: { startDateTime: msftDaysAgo(180), endDateTime: msftDaysAgo(0) },
        pagination: true,
      },
      {
        name: 'Events',
        path: '/v1.0/users/[user_id]/events',
        pagination: true,
        refs: [
          {
            name: 'Event',
            accessor: 'value[0].id',
            pathReplacement: '[event_id]',
          },
        ],
      },
      {
        name: 'Event',
        path: '/v1.0/users/[user_id]/events/[event_id]',
      },
      {
        name: 'Mailbox Settings',
        path: '/v1.0/users/[user_id]/mailboxSettings',
      },
      {
        name: 'Groups',
        path: '/v1.0/groups',
        pagination: true,
        refs: [
          {
            name: 'Group',
            accessor: 'value[0].id',
            pathReplacement: '[group_id]',
          },
          {
            name: 'Group Members',
            accessor: 'value[0].id',
            pathReplacement: '[group_id]',
          },
        ],
      },
      {
        name: 'Group',
        path: '/v1.0/groups/[group_id]',
      },
      {
        name: 'Group Members',
        path: '/v1.0/groups/[group_id]/members',
        params: { $select: 'id', $count: 'true' },
        pagination: true,
      },
    ],
  },
  'outlook-mail': {
    name: 'Outlook Mail',
    pageSizeParam: '$top',
    nextLinkAccessor: '@odata.nextLink',
    endpoints: [
      {
        name: 'Users',
        path: '/v1.0/users',
        params: { $select: 'id,mail,otherMails' },
        pagination: true,
        refs: [
          {
            name: 'User',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Mailbox Settings',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Messages Sent',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Messages Sent (folder by name)',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
          {
            name: 'Message',
            accessor: 'value[0].id',
            pathReplacement: '[user_id]',
          },
        ],
      },
      {
        name: 'User',
        path: '/v1.0/users/[user_id]',
        params: { $select: 'id,mail' },
      },
      {
        name: 'Mailbox Settings',
        path: '/v1.0/users/[user_id]/mailboxSettings',
      },
      {
        name: 'Messages Sent',
        path: '/v1.0/users/[user_id]/mailFolders/SentItems/messages',
        // same shape Worklytics sends (ODataGraphRequest.toFilter)
        params: { $filter: `SentDateTime gt ${msftDaysAgo(30)} and SentDateTime lt ${msftDaysAgo(0)}`, $orderby: 'SentDateTime desc' },
        pagination: true,
        refs: [
          {
            name: 'Message',
            accessor: 'value[0].id',
            pathReplacement: '[message_id]',
          },
        ],
      },
      {
        name: 'Messages Sent (folder by name)',
        path: "/v1.0/users/[user_id]/mailFolders('SentItems')/messages",
        pagination: true,
        refs: [
          {
            // fallback, if no message was sent within the 'Messages Sent' date window
            name: 'Message',
            accessor: 'value[0].id',
            pathReplacement: '[message_id]',
          },
        ],
      },
      {
        name: 'Message',
        path: '/v1.0/users/[user_id]/messages/[message_id]',
      },
      {
        name: 'Groups',
        path: '/v1.0/groups',
        pagination: true,
        refs: [
          {
            name: 'Group',
            accessor: 'value[0].id',
            pathReplacement: '[group_id]',
          },
          {
            name: 'Group Members',
            accessor: 'value[0].id',
            pathReplacement: '[group_id]',
          },
        ],
      },
      {
        name: 'Group',
        path: '/v1.0/groups/[group_id]',
      },
      {
        name: 'Group Members',
        path: '/v1.0/groups/[group_id]/members',
        params: { $select: 'id', $count: 'true' },
        pagination: true,
      },
    ],
  },
  'slack-discovery-api': {
    name: 'Slack Discovery API',
    endpoints: [
      {
        name: 'Workspaces',
        path: '/api/discovery.enterprise.info',
        refs: [
          {
            name: 'Workspace Conversations',
            accessor: 'enterprise.teams[0].id',
            paramReplacement: 'team',
          },
          {
            name: 'Workspace Channel Messages',
            accessor: 'enterprise.teams[0].id',
            paramReplacement: 'team',
          },
          {
            name: 'Workspace Channel Info',
            accessor: 'enterprise.teams[0].id',
            paramReplacement: 'team',
          },
        ],
      },
      {
        name: 'Users',
        path: '/api/discovery.users.list',
        params: { include_deleted: true },
      },
      {
        name: 'Workspace Conversations',
        path: '/api/discovery.conversations.list',
        params: { limit: 10, team: null },
        refs: [
          {
            name: 'Workspace Channel Messages',
            accessor: 'channels[0].id',
            paramReplacement: 'channel',
          },
          {
            name: 'Channel Direct Messages',
            accessor: 'channels[0].id',
            paramReplacement: 'channel',
          },
          {
            name: 'Workspace Channel Info',
            accessor: 'channels[0].id',
            paramReplacement: 'channel',
          },
        ],
      },
      {
        name: 'Workspace Channel Messages',
        path: '/api/discovery.conversations.history',
        params: { limit: 10, team: null, channel: null },
      },
      {
        name: 'Direct Messages',
        path: '/api/discovery.conversations.list',
        params: { limit: 10 },
      },
      {
        name: 'Channel Direct Messages',
        path: '/api/discovery.conversations.history',
        params: { limit: 10, channel: null },
      },
      {
        name: 'Workspace Channel Info',
        path: '/api/discovery.conversations.info',
        params: { limit: 1, team: null, channel: null },
      },
    ],
  },
  zoom: {
    name: 'Zoom',
    endpoints: [
      {
        name: 'Users',
        path: '/v2/users',
      },
    ],
  },
};

// legacy name of the Entra ID connector, still supported by Terraform
spec['azure-ad'] = spec['msft-entra-id'];

export default spec;
