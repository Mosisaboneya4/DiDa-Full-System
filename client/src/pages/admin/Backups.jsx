import { useCallback, useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import {
  createBackup,
  deleteBackup,
  downloadBackup,
  getBackups,
} from '../../api/admin';
import {
  Alert,
  Button,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  Modal,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import {
  DatabaseIcon,
  DownloadIcon,
  PlusIcon,
  TrashIcon,
} from '../../components/icons';

const formatBytes = (value) => {
  const bytes = Number(value) || 0;
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
};

const formatDate = (value) => {
  if (!value) return '—';
  return new Date(value).toLocaleString();
};

const Backups = () => {
  const [backups, setBackups] = useState([]);
  const [loading, setLoading] = useState(true);
  const [creating, setCreating] = useState(false);
  const [downloadingId, setDownloadingId] = useState(null);
  const [deleteTarget, setDeleteTarget] = useState(null);
  const [deleting, setDeleting] = useState(false);
  const [notice, setNotice] = useState(null);

  const fetchBackups = useCallback(async () => {
    try {
      const response = await getBackups();
      if (response.success) {
        setBackups(response.data);
      }
    } catch (error) {
      console.error('Failed to fetch backups:', error);
      setNotice({
        tone: 'error',
        message:
          error.response?.data?.message || 'Could not load the backup list.',
      });
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchBackups();
  }, [fetchBackups]);

  const handleCreate = async () => {
    setCreating(true);
    setNotice(null);

    try {
      const response = await createBackup();
      if (!response.success) {
        throw new Error(response.message || 'Could not create the backup.');
      }
      setNotice({
        tone: 'success',
        message: `Backup ${response.data.filename} created successfully.`,
      });
      await fetchBackups();
    } catch (error) {
      setNotice({
        tone: 'error',
        message:
          error.response?.data?.message ||
          error.message ||
          'Could not create the backup. Please try again.',
      });
    } finally {
      setCreating(false);
    }
  };

  const handleDownload = async (backup) => {
    setDownloadingId(backup._id);
    setNotice(null);

    try {
      const { blob, filename } = await downloadBackup(
        backup._id,
        backup.filename
      );
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      link.download = filename;
      document.body.appendChild(link);
      link.click();
      link.remove();
      URL.revokeObjectURL(url);
      setNotice({ tone: 'success', message: 'Backup download started.' });
    } catch (error) {
      setNotice({
        tone: 'error',
        message:
          error.response?.data?.message || 'Could not download the backup.',
      });
    } finally {
      setDownloadingId(null);
    }
  };

  const handleDelete = async () => {
    if (!deleteTarget) return;
    setDeleting(true);
    setNotice(null);

    try {
      const response = await deleteBackup(deleteTarget._id);
      if (!response.success) {
        throw new Error(response.message || 'Could not delete the backup.');
      }
      setNotice({
        tone: 'success',
        message: `Backup ${deleteTarget.filename} deleted.`,
      });
      setDeleteTarget(null);
      await fetchBackups();
    } catch (error) {
      setNotice({
        tone: 'error',
        message:
          error.response?.data?.message ||
          error.message ||
          'Could not delete the backup.',
      });
    } finally {
      setDeleting(false);
    }
  };

  return (
    <DashboardLayout
      eyebrow="Administration"
      title="Backup data"
      description="Compile every system record into a JSON backup file. Backups are stored securely in the database and can be downloaded at any time."
      actions={
        <Button onClick={handleCreate} disabled={creating}>
          <PlusIcon className="h-4 w-4" />
          {creating ? 'Creating backup...' : 'Create backup'}
        </Button>
      }
    >
      <div className="space-y-4">
        {notice ? <Alert tone={notice.tone}>{notice.message}</Alert> : null}

        {loading ? (
          <LoadingState label="Loading backups..." />
        ) : (
          <Card>
            <CardHeader
              title="Stored backups"
              description={`${backups.length} backup${backups.length === 1 ? '' : 's'} available`}
            />

            {backups.length === 0 ? (
              <EmptyState
                icon={<DatabaseIcon className="h-4 w-4" />}
                title="No backups yet"
                description="Create a backup to export all users, wallets, trips, payments, routes, and other system records into a downloadable JSON file."
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <Th>File</Th>
                      <Th>Created</Th>
                      <Th>Size</Th>
                      <Th>Records</Th>
                      <Th>Created by</Th>
                      <Th className="text-right">Actions</Th>
                    </tr>
                  </thead>
                  <tbody>
                    {backups.map((backup) => (
                      <Tr key={backup._id}>
                        <Td className="font-mono text-[12px] text-ink">
                          {backup.filename}
                        </Td>
                        <Td className="whitespace-nowrap text-[13px] text-muted">
                          {formatDate(backup.createdAt)}
                        </Td>
                        <Td className="whitespace-nowrap text-[13px] text-muted">
                          {formatBytes(backup.size)}
                        </Td>
                        <Td className="whitespace-nowrap text-[13px] text-muted">
                          {Number(backup.totalRecords || 0).toLocaleString()}
                        </Td>
                        <Td className="whitespace-nowrap text-[13px] text-muted">
                          {backup.createdBy?.fullName || 'Admin'}
                        </Td>
                        <Td>
                          <div className="flex items-center justify-end gap-2">
                            <Button
                              variant="secondary"
                              size="sm"
                              onClick={() => handleDownload(backup)}
                              disabled={downloadingId === backup._id}
                            >
                              <DownloadIcon className="h-3.5 w-3.5" />
                              {downloadingId === backup._id
                                ? 'Downloading...'
                                : 'Download'}
                            </Button>
                            <Button
                              variant="danger"
                              size="sm"
                              onClick={() => setDeleteTarget(backup)}
                              aria-label={`Delete ${backup.filename}`}
                            >
                              <TrashIcon className="h-3.5 w-3.5" />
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
      </div>

      <Modal
        open={Boolean(deleteTarget)}
        onClose={() => (deleting ? null : setDeleteTarget(null))}
        title="Delete backup?"
        description={
          deleteTarget
            ? `${deleteTarget.filename} will be removed permanently.`
            : undefined
        }
        footer={
          <>
            <Button
              variant="secondary"
              onClick={() => setDeleteTarget(null)}
              disabled={deleting}
            >
              Cancel
            </Button>
            <Button
              variant="danger-solid"
              onClick={handleDelete}
              disabled={deleting}
            >
              {deleting ? 'Deleting...' : 'Delete backup'}
            </Button>
          </>
        }
      >
        <p className="text-sm text-muted">
          Download the file first if you still need it. This action cannot be
          undone.
        </p>
      </Modal>
    </DashboardLayout>
  );
};

export default Backups;
