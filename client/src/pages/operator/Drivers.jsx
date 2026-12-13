import { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { createDriver, getDrivers } from '../../api/operator';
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
  StatCard,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import {
  BusIcon,
  IdCardIcon,
  PlusIcon,
  TrendingIcon,
  UsersIcon,
} from '../../components/icons';

const Drivers = () => {
  const [drivers, setDrivers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [showModal, setShowModal] = useState(false);
  const [form, setForm] = useState({
    fullName: '',
    email: '',
    password: '',
    licenseNumber: '',
  });
  const [formError, setFormError] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    const fetchDrivers = async () => {
      try {
        const response = await getDrivers();
        if (response.success) {
          setDrivers(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch drivers:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchDrivers();
  }, []);

  const search = query.trim().toLowerCase();
  const filteredDrivers = drivers.filter((driver) =>
    [driver.fullName, driver.email, driver.licenseNumber, driver.assignedBusId?.plateNumber].some(
      (value) => String(value || '').toLowerCase().includes(search)
    )
  );

  const onlineCount = drivers.filter((driver) => driver.isOnline).length;
  const assignedCount = drivers.filter((driver) => driver.assignedBusId).length;

  const openCreate = () => {
    setForm({
      fullName: '',
      email: '',
      password: '',
      licenseNumber: '',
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
        password: form.password,
        licenseNumber: form.licenseNumber.trim(),
      };

      if (!payload.fullName || !payload.email || !payload.password || !payload.licenseNumber) {
        throw new Error(
          'Full name, email, password, and license number are required.'
        );
      }

      const response = await createDriver(payload);
      if (!response.success) {
        throw new Error(response.message || 'Failed to create the driver.');
      }

      setShowModal(false);
      const data = await getDrivers();
      if (data.success) {
        setDrivers(data.data);
      }
    } catch (error) {
      setFormError(
        error?.response?.data?.message || error?.message || 'Failed to create the driver.'
      );
    } finally {
      setSaving(false);
    }
  };

  return (
    <DashboardLayout
      eyebrow="Fleet"
      title="Drivers"
      description="Driver accounts, online status, and the bus each driver is currently operating."
      actions={
        <>
          <Badge tone="neutral">{drivers.length} drivers</Badge>
          <Button size="sm" onClick={openCreate}>
            <PlusIcon className="h-3.5 w-3.5" />
            Add driver
          </Button>
        </>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Total drivers"
              value={drivers.length}
              hint="Operator workforce"
              icon={<UsersIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Online now"
              value={onlineCount}
              hint="Accepting NFC taps"
              icon={<TrendingIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Assigned"
              value={assignedCount}
              hint="Linked to a bus"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Offline"
              value={drivers.length - onlineCount}
              hint="Not on duty"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Driver roster"
              description={`${filteredDrivers.length} of ${drivers.length} drivers`}
              actions={
                <SearchInput
                  value={query}
                  onChange={(event) => setQuery(event.target.value)}
                  placeholder="Search drivers..."
                  className="w-full sm:w-64"
                />
              }
            />

            {filteredDrivers.length === 0 ? (
              <EmptyState
                icon={<UsersIcon className="h-4 w-4" />}
                title={drivers.length === 0 ? 'No drivers yet' : 'No matching drivers'}
                description={
                  drivers.length === 0
                    ? 'Driver accounts created through this form will appear here.'
                    : 'Try a different name, license number, or bus.'
                }
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <Th>Driver</Th>
                      <Th>License number</Th>
                      <Th>Status</Th>
                      <Th>Assigned bus</Th>
                    </tr>
                  </thead>
                  <tbody>
                    {filteredDrivers.map((driver) => (
                      <Tr key={driver._id}>
                        <Td>
                          <div className="flex items-center gap-3">
                            <Avatar name={driver.fullName} />
                            <div className="min-w-0">
                              <p className="truncate text-[13px] font-medium text-ink">
                                {driver.fullName}
                              </p>
                              <p className="truncate text-xs text-muted">{driver.email}</p>
                            </div>
                          </div>
                        </Td>
                        <Td className="whitespace-nowrap font-mono text-xs text-muted">
                          {driver.licenseNumber || '—'}
                        </Td>
                        <Td>
                          <Badge tone={driver.isOnline ? 'green' : 'neutral'} dot>
                            {driver.isOnline ? 'Online' : 'Offline'}
                          </Badge>
                        </Td>
                        <Td>
                          {driver.assignedBusId ? (
                            <div className="flex items-center gap-2">
                              <BusIcon className="h-3.5 w-3.5 shrink-0 text-faint" />
                              <span className="font-mono text-[13px] text-ink">
                                {driver.assignedBusId.plateNumber}
                              </span>
                              <span className="text-xs text-muted">
                                · {driver.assignedBusId.capacity} seats
                              </span>
                            </div>
                          ) : (
                            <span className="text-xs text-muted">Unassigned</span>
                          )}
                        </Td>
                      </Tr>
                    ))}
                  </tbody>
                </Table>
              </TableWrap>
            )}
          </Card>
        </>
      )}

      <Modal
        open={showModal}
        onClose={() => setShowModal(false)}
        title="Add driver"
        description="Create a driver account with full name, email, password, and license number."
        footer={
          <>
            <Button variant="secondary" onClick={() => setShowModal(false)}>
              Cancel
            </Button>
            <Button type="submit" form="driver-form" disabled={saving}>
              {saving ? 'Saving...' : 'Create driver'}
            </Button>
          </>
        }
      >
        <form id="driver-form" onSubmit={handleSubmit} className="space-y-4">
          {formError ? <Alert tone="error">{formError}</Alert> : null}

          <Field label="Full name" htmlFor="driver-fullName">
            <Input
              id="driver-fullName"
              value={form.fullName}
              onChange={(event) => setForm({ ...form, fullName: event.target.value })}
              required
            />
          </Field>

          <Field label="Email" htmlFor="driver-email">
            <Input
              id="driver-email"
              type="email"
              value={form.email}
              onChange={(event) => setForm({ ...form, email: event.target.value })}
              required
            />
          </Field>

          <Field label="Password" htmlFor="driver-password">
            <Input
              id="driver-password"
              type="password"
              value={form.password}
              onChange={(event) => setForm({ ...form, password: event.target.value })}
              required
            />
          </Field>

          <Field label="License number" htmlFor="driver-licenseNumber">
            <Input
              id="driver-licenseNumber"
              value={form.licenseNumber}
              onChange={(event) => setForm({ ...form, licenseNumber: event.target.value })}
              required
            />
          </Field>
        </form>
      </Modal>
    </DashboardLayout>
  );
};

export default Drivers;
