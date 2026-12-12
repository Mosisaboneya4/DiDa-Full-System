import { useCallback, useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import {
  createUser,
  deleteUser,
  getUsers,
  updateUser,
} from '../../api/admin';
import {
  Alert,
  Avatar,
  Badge,
  Button,
  Card,
  CardHeader,
  EmptyState,
  Field,
  Input,
  LoadingState,
  Modal,
  SearchInput,
  Select,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import { PencilIcon, TrashIcon, UsersIcon } from '../../components/icons';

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

const emptyForm = {
  fullName: '',
  email: '',
  password: '',
  role: 'driver',
  licenseNumber: '',
  phone: '',
};

const Users = () => {
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [showModal, setShowModal] = useState(false);
  const [editingUser, setEditingUser] = useState(null);
  const [form, setForm] = useState(emptyForm);
  const [formError, setFormError] = useState('');
  const [saving, setSaving] = useState(false);
  const [notice, setNotice] = useState(null);

  const fetchUsers = useCallback(async () => {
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
  }, []);

  useEffect(() => {
    fetchUsers();
  }, [fetchUsers]);

  const search = query.trim().toLowerCase();
  const filteredUsers = users.filter((user) =>
    [user.fullName, user.email, user.role].some((value) =>
      String(value || '').toLowerCase().includes(search)
    )
  );

  const openCreate = () => {
    setEditingUser(null);
    setForm(emptyForm);
    setFormError('');
    setShowModal(true);
  };

  const openEdit = (user) => {
    setEditingUser(user);
    setForm({
      fullName: user.fullName || '',
      email: user.email || '',
      password: '',
      role: user.role || 'driver',
      licenseNumber: user.role === 'driver' ? user.licenseNumber || '' : '',
      phone: user.phone || '',
    });
    setFormError('');
    setShowModal(true);
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    setSaving(true);
    setFormError('');

    try {
      const payload = {
        fullName: form.fullName.trim(),
        email: form.email.trim(),
        role: form.role,
        phone: form.phone.trim(),
      };

      if (form.role === 'driver') {
        if (!form.licenseNumber.trim()) {
          throw new Error('License number is required for driver accounts.');
        }
        payload.licenseNumber = form.licenseNumber.trim();
      }

      if (!editingUser || form.password) {
        payload.password = form.password;
      }

      const response = editingUser
        ? await updateUser(editingUser._id, payload)
        : await createUser(payload);

      if (!response.success) {
        throw new Error(response.message || 'Failed to save the account.');
      }

      setShowModal(false);
      setNotice({
        tone: 'success',
        message: editingUser ? 'Account updated.' : 'Account created.',
      });
      await fetchUsers();
    } catch (error) {
      setFormError(error.message || 'Failed to save the account.');
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (user) => {
    if (!window.confirm(`Delete ${user.fullName}? This cannot be undone.`)) {
      return;
    }

    try {
      const response = await deleteUser(user._id);
      if (!response.success) {
        throw new Error(response.message || 'Failed to delete the account.');
      }
      setNotice({ tone: 'success', message: `${user.fullName} deleted.` });
      await fetchUsers();
    } catch (error) {
      setNotice({
        tone: 'error',
        message: error.message || 'Failed to delete the account.',
      });
    }
  };

  return (
    <DashboardLayout
      eyebrow="Administration"
      title="User accounts"
      description="Every account with access to the DiDa Transit platform."
      actions={
        <Button onClick={openCreate}>
          <UsersIcon className="h-4 w-4" />
          Add account
        </Button>
      }
    >
      {notice ? <Alert tone={notice.tone}>{notice.message}</Alert> : null}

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
                    <Th className="text-right">Actions</Th>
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
                      <Td>
                        <div className="flex justify-end gap-2">
                          <Button size="sm" variant="secondary" onClick={() => openEdit(user)}>
                            <PencilIcon className="h-3.5 w-3.5" />
                            Edit
                          </Button>
                          <Button size="sm" variant="danger" onClick={() => handleDelete(user)}>
                            <TrashIcon className="h-3.5 w-3.5" />
                            Delete
                          </Button>
                        </div>
                      </Td>
                    </Tr>
                  ))}
                </tbody>
              </Table>
            </TableWrap>
          )}
        </Card>
      )}

      <Modal
        open={showModal}
        onClose={() => setShowModal(false)}
        title={editingUser ? 'Edit account' : 'Add account'}
        description={
          editingUser
            ? 'Update the account details.'
            : 'Create a driver, operator, authority, passenger, or admin account.'
        }
        footer={
          <>
            <Button variant="secondary" onClick={() => setShowModal(false)}>
              Cancel
            </Button>
            <Button type="submit" form="user-form" disabled={saving}>
              {saving ? 'Saving...' : editingUser ? 'Save changes' : 'Create account'}
            </Button>
          </>
        }
      >
        <form id="user-form" onSubmit={handleSubmit} className="space-y-4">
          {formError ? <Alert tone="error">{formError}</Alert> : null}

          <Field label="Full name" htmlFor="user-fullName">
            <Input
              id="user-fullName"
              value={form.fullName}
              onChange={(event) => setForm({ ...form, fullName: event.target.value })}
              required
            />
          </Field>

          <Field label="Email" htmlFor="user-email">
            <Input
              id="user-email"
              type="email"
              value={form.email}
              onChange={(event) => setForm({ ...form, email: event.target.value })}
              required
            />
          </Field>

          <Field label="Password" htmlFor="user-password">
            <Input
              id="user-password"
              type="password"
              value={form.password}
              onChange={(event) => setForm({ ...form, password: event.target.value })}
              required={!editingUser}
            />
          </Field>

          <Field label="Role" htmlFor="user-role">
            <Select
              id="user-role"
              value={form.role}
              onChange={(event) => setForm({ ...form, role: event.target.value })}
            >
              {Object.keys(roleLabels).map((role) => (
                <option key={role} value={role}>
                  {roleLabels[role]}
                </option>
              ))}
            </Select>
          </Field>

          {form.role === 'driver' ? (
            <Field label="License number" htmlFor="user-licenseNumber">
              <Input
                id="user-licenseNumber"
                value={form.licenseNumber}
                onChange={(event) =>
                  setForm({ ...form, licenseNumber: event.target.value })
                }
                required
              />
            </Field>
          ) : null}

          <Field label="Phone (optional)" htmlFor="user-phone">
            <Input
              id="user-phone"
              value={form.phone}
              onChange={(event) => setForm({ ...form, phone: event.target.value })}
            />
          </Field>
        </form>
      </Modal>
    </DashboardLayout>
  );
};

export default Users;
