import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getUsers } from '../../api/admin';
import {
  Avatar,
  Badge,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  SearchInput,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import { UsersIcon } from '../../components/icons';

const roleLabels = {
  admin: 'Admin',
  bus_operator: 'Operator',
  transport_authority: 'Authority',
  driver: 'Driver',
  passenger: 'Passenger',
};

const roleTones = {
  admin: 'purple',
  bus_operator: 'blue',
  transport_authority: 'amber',
  driver: 'green',
  passenger: 'neutral',
};

const Users = () => {
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');

  useEffect(() => {
    const fetchUsers = async () => {
      try {
        const response = await getUsers();
        if (response.success) {
          setUsers(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch users:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchUsers();
  }, []);

  const search = query.trim().toLowerCase();
  const filteredUsers = users.filter((user) =>
    [user.fullName, user.email, user.role].some((value) =>
      String(value || '').toLowerCase().includes(search)
    )
  );

  return (
    <DashboardLayout
      eyebrow="Administration"
      title="User accounts"
      description="Every account with access to the DiDa Transit platform."
    >
      {loading ? (
        <LoadingState />
      ) : (
        <Card>
          <CardHeader
            title="All users"
            description={`${filteredUsers.length} of ${users.length} accounts`}
            actions={
              <SearchInput
                value={query}
                onChange={(event) => setQuery(event.target.value)}
                placeholder="Search users..."
                className="w-full sm:w-64"
              />
            }
          />

          {filteredUsers.length === 0 ? (
            <EmptyState
              icon={<UsersIcon className="h-4 w-4" />}
              title={users.length === 0 ? 'No users yet' : 'No matching users'}
              description={
                users.length === 0
                  ? 'Accounts will appear here once they are created.'
                  : 'Try a different name, email, or role.'
              }
            />
          ) : (
            <TableWrap>
              <Table>
                <thead>
                  <tr>
                    <Th>User</Th>
                    <Th>Role</Th>
                    <Th>Status</Th>
                    <Th>Joined</Th>
                  </tr>
                </thead>
                <tbody>
                  {filteredUsers.map((user) => (
                    <Tr key={user._id}>
                      <Td>
                        <div className="flex items-center gap-3">
                          <Avatar name={user.fullName} />
                          <div className="min-w-0">
                            <p className="truncate text-[13px] font-medium text-ink">
                              {user.fullName}
                            </p>
                            <p className="truncate text-xs text-muted">{user.email}</p>
                          </div>
                        </div>
                      </Td>
                      <Td>
                        <Badge tone={roleTones[user.role] || 'neutral'}>
                          {roleLabels[user.role] || user.role}
                        </Badge>
                      </Td>
                      <Td>
                        <span className="inline-flex items-center gap-1.5 text-xs text-muted">
                          <span className="h-1.5 w-1.5 rounded-full bg-emerald-500" />
                          Active
                        </span>
                      </Td>
                      <Td className="whitespace-nowrap text-xs text-muted">
                        {new Date(user.createdAt).toLocaleDateString()}
                      </Td>
                    </Tr>
                  ))}
                </tbody>
              </Table>
            </TableWrap>
          )}
        </Card>
      )}
    </DashboardLayout>
  );
};

export default Users;
