import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getAuthorityBuses, registerBus } from '../../api/authority';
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
  StatCard,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import { BusIcon, IdCardIcon, PlusIcon, RouteIcon } from '../../components/icons';

const emptyForm = {
  plateNumber: '',
  capacity: '',
  status: 'Active',
};

const Buses = () => {
  const [buses, setBuses] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [showModal, setShowModal] = useState(false);
  const [formData, setFormData] = useState(emptyForm);
  const [saving, setSaving] = useState(false);
  const [modalError, setModalError] = useState('');
  const [status, setStatus] = useState(null);

  const fetchBuses = async () => {
    try {
      const response = await getAuthorityBuses();
      if (response.success) {
        setBuses(response.data);
      }
    } catch (error) {
      console.error('Failed to fetch buses:', error);
      setStatus({ tone: 'error', message: 'Could not load buses.' });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchBuses();
  }, []);

  const openCreate = () => {
    setFormData(emptyForm);
    setModalError('');
    setShowModal(true);
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    setSaving(true);
    setModalError('');

    try {
      const response = await registerBus({
        ...formData,
        capacity: parseInt(formData.capacity, 10),
      });

      if (response.success) {
        setShowModal(false);
        setStatus({ tone: 'success', message: 'Bus registered successfully.' });
        await fetchBuses();
      }
    } catch (error) {
      console.error('Failed to register bus:', error);
      setModalError(error.response?.data?.message || 'Failed to register bus.');
    } finally {
      setSaving(false);
    }
  };

  const search = query.trim().toLowerCase();
  const filteredBuses = buses.filter((bus) =>
    [
      bus.plateNumber,
      bus.status,
      bus.assignedDriverId?.fullName,
      bus.assignedRouteId?.routeName,
    ].some((value) => String(value || '').toLowerCase().includes(search))
  );

  const activeCount = buses.filter((bus) => bus.status === 'Active').length;
  const assignedCount = buses.filter((bus) => bus.assignedDriverId).length;

  return (
    <DashboardLayout
      eyebrow="Network"
      title="Buses"
      description="Register vehicles and monitor how the fleet is assigned across routes and drivers."
      actions={
        <Button onClick={openCreate}>
          <PlusIcon className="h-4 w-4" />
          Register bus
        </Button>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
            <StatCard
              label="Total buses"
              value={buses.length}
              hint="Registered fleet"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Active"
              value={activeCount}
              hint="Available for service"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Assigned drivers"
              value={assignedCount}
              hint="Vehicles with a driver"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
          </div>

          <div className="mt-6 space-y-3">
            {status && <Alert tone={status.tone}>{status.message}</Alert>}

            <Card>
              <CardHeader
                title="Registered buses"
                description={`${filteredBuses.length} of ${buses.length} vehicles`}
                actions={
                  <SearchInput
                    value={query}
                    onChange={(event) => setQuery(event.target.value)}
                    placeholder="Search buses..."
                    className="w-full sm:w-64"
                  />
                }
              />

              {filteredBuses.length === 0 ? (
                <EmptyState
                  icon={<BusIcon className="h-4 w-4" />}
                  title={buses.length === 0 ? 'No buses registered' : 'No matching buses'}
                  description={
                    buses.length === 0
                      ? 'Register the first bus to add it to the fleet.'
                      : 'Try a different plate number, driver, or route.'
                  }
                  action={
                    buses.length === 0 ? (
                      <Button onClick={openCreate} size="sm">
                        <PlusIcon className="h-3.5 w-3.5" />
                        Register bus
                      </Button>
                    ) : null
                  }
                />
              ) : (
                <TableWrap>
                  <Table>
                    <thead>
                      <tr>
                        <Th>Bus</Th>
                        <Th>Capacity</Th>
                        <Th>Status</Th>
                        <Th>Driver</Th>
                        <Th>Route</Th>
                      </tr>
                    </thead>
                    <tbody>
                      {filteredBuses.map((bus) => (
                        <Tr key={bus._id}>
                          <Td>
                            <div className="flex items-center gap-2.5">
                              <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
                                <BusIcon className="h-3.5 w-3.5" />
                              </span>
                              <span className="font-mono text-[13px] font-medium text-ink">
                                {bus.plateNumber}
                              </span>
                            </div>
                          </Td>
                          <Td className="whitespace-nowrap text-muted">{bus.capacity} seats</Td>
                          <Td>
                            <Badge tone={bus.status === 'Active' ? 'green' : 'red'} dot>
                              {bus.status}
                            </Badge>
                          </Td>
                          <Td>
                            {bus.assignedDriverId ? (
                              <div className="flex items-center gap-2.5">
                                <Avatar
                                  name={bus.assignedDriverId.fullName}
                                  className="h-7 w-7 text-[10px]"
                                />
                                <span className="truncate text-[13px] text-ink">
                                  {bus.assignedDriverId.fullName}
                                </span>
                              </div>
                            ) : (
                              <span className="text-xs text-muted">Unassigned</span>
                            )}
                          </Td>
                          <Td>
                            {bus.assignedRouteId ? (
                              <div className="flex items-start gap-2">
                                <RouteIcon className="mt-0.5 h-3.5 w-3.5 shrink-0 text-faint" />
                                <div className="min-w-0">
                                  <p className="truncate text-[13px] text-ink">
                                    {bus.assignedRouteId.routeName}
                                  </p>
                                  <p className="truncate text-xs text-muted">
                                    {bus.assignedRouteId.startStop} →{' '}
                                    {bus.assignedRouteId.endStop}
                                  </p>
                                </div>
                              </div>
                            ) : (
                              <span className="text-xs text-muted">No route</span>
                            )}
                          </Td>
                        </Tr>
                      ))}
                    </tbody>
                  </Table>
                </TableWrap>
              )}
            </Card>
          </div>

          <Modal
            open={showModal}
            onClose={() => setShowModal(false)}
            title="Register bus"
            description="Add a new vehicle to the city fleet."
            footer={
              <>
                <Button variant="secondary" onClick={() => setShowModal(false)}>
                  Cancel
                </Button>
                <Button type="submit" form="bus-form" disabled={saving}>
                  {saving ? 'Registering...' : 'Register bus'}
                </Button>
              </>
            }
          >
            <form id="bus-form" onSubmit={handleSubmit} className="space-y-4">
              {modalError && <Alert tone="error">{modalError}</Alert>}

              <Field label="Plate number" htmlFor="plateNumber">
                <Input
                  id="plateNumber"
                  value={formData.plateNumber}
                  onChange={(event) =>
                    setFormData({ ...formData, plateNumber: event.target.value })
                  }
                  placeholder="e.g. BUS-004"
                  required
                />
              </Field>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <Field label="Capacity" htmlFor="capacity">
                  <Input
                    id="capacity"
                    type="number"
                    min="1"
                    value={formData.capacity}
                    onChange={(event) =>
                      setFormData({ ...formData, capacity: event.target.value })
                    }
                    placeholder="45"
                    required
                  />
                </Field>
                <Field label="Status" htmlFor="status">
                  <Select
                    id="status"
                    value={formData.status}
                    onChange={(event) =>
                      setFormData({ ...formData, status: event.target.value })
                    }
                  >
                    <option value="Active">Active</option>
                    <option value="Inactive">Inactive</option>
                  </Select>
                </Field>
              </div>
            </form>
          </Modal>
        </>
      )}
    </DashboardLayout>
  );
};

export default Buses;
